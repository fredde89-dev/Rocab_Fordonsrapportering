// ignore_for_file: use_build_context_synchronously

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';

import '../api_service.dart';
import '../utils/vehicle_type_utils.dart';
import '../widgets/app_branding.dart';
import 'workshop_board_screen.dart';
import 'quick_report_screen.dart';
import 'profile_settings_screen.dart';
import 'notifications_screen.dart';
import 'my_reports_screen.dart';
import 'dashboard_screen.dart';
import '../widgets/top_nav_actions.dart';

class ManageVehiclesScreen extends StatefulWidget {
  final String token;

  const ManageVehiclesScreen({super.key, required this.token});

  @override
  State<ManageVehiclesScreen> createState() => _ManageVehiclesScreenState();
}

class _ManageVehiclesScreenState extends State<ManageVehiclesScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<dynamic> vehicles = [];
  bool isLoading = true;
  String error = '';
  String selectedType = 'alla';
  String selectedStatus = 'alla';
  String selectedSort = 'registration_number';
  bool sortDescending = false;
  bool includeArchived = true;
  bool _toolbarExpanded = false;
  Timer? _searchDebounce;

  static const Color accent = Color.fromARGB(255, 255, 106, 0);

  static const Map<String, int> _typeOrder = {
    'lastbil': 0,
    'släp': 1,
    'maskin': 2,
    'personbil': 3,
    'lastväxlarflak': 4,
    'redskap': 5,
  };

  static const Map<String, String> _typeLabels = {
    'alla': 'Alla typer',
    'lastbil': 'Lastbil',
    'släp': 'Släp',
    'maskin': 'Maskin',
    'lastväxlarflak': 'Flak',
    'personbil': 'Personbil',
    'redskap': 'Redskap',
  };

  static const Map<String, String> _statusLabels = {
    'alla': 'Alla lägen',
    'fault': 'Fel',
    'service': 'Service',
    'workshop': 'Verkstad',
    'ok': 'OK',
    'do_not_use': 'Kör ej',
  };

  static const Map<String, String> _sortLabels = {
    'registration_number': 'Regnummer',
    'type': 'Typ',
    'status': 'Status',
    'updated_at': 'Senast ändrad',
    'open_reports': 'Öppna fel',
    'planned_services': 'Planerad service',
  };

  @override
  void initState() {
    super.initState();
    _loadVehicles();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadVehicles() async {
    setState(() {
      isLoading = true;
      error = '';
    });

    try {
      final data = await ApiService.getVehicles(
        widget.token,
        search: _searchController.text.trim(),
        type: selectedType,
        status: selectedStatus,
        includeArchived: includeArchived,
        sortBy: selectedSort,
        descending: sortDescending,
      );

      if (!mounted) return;
      final items =
          data.map((item) => Map<String, dynamic>.from(item as Map)).toList()
            ..sort((a, b) {
              final typeCompare = (_typeOrder[a['type']] ?? 99).compareTo(
                _typeOrder[b['type']] ?? 99,
              );
              if (typeCompare != 0) return typeCompare;
              return (a['registration_number']?.toString() ?? '').compareTo(
                b['registration_number']?.toString() ?? '',
              );
            });

      setState(() {
        vehicles = items;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        error = '$e';
        isLoading = false;
      });
    }
  }

  Future<void> _refresh() => _loadVehicles();

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), _loadVehicles);
  }

  bool _isArchived(Map<String, dynamic> vehicle) {
    final raw = vehicle['is_archived'];
    if (raw is bool) return raw;
    return raw?.toString().toLowerCase() == 'true';
  }

  int _readInt(Map<String, dynamic> vehicle, String key) {
    final value = vehicle[key];
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  bool _showsKilometer(String type) => type == 'lastbil' || type == 'personbil';
  bool _showsOperatingHours(String type) => type == 'maskin';

  Future<void> _pickAndImportVehicles() async {
    try {
      final result = await FilePicker.pickFiles(
        withData: true,
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'xls', 'csv'],
      );
      if (result == null || result.files.isEmpty) return;

      final file = result.files.single;
      final bytes = file.bytes;
      if (bytes == null || bytes.isEmpty) {
        throw Exception('Kunde inte läsa filen');
      }

      final preview = await ApiService.importVehiclesSpreadsheet(
        widget.token,
        bytes,
        file.name,
        dryRun: true,
      );

      if (!mounted) return;

      final confirmed =
          await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              backgroundColor: const Color(0xFF171717),
              title: const Text('Förhandsgranska fordonsimport'),
              content: SizedBox(
                width: 520,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      preview['message']?.toString() ??
                          'Förhandsgranskning klar.',
                    ),
                    const SizedBox(height: 12),
                    Text('Skulle skapa: ${preview['created'] ?? 0}'),
                    Text('Skulle uppdatera: ${preview['updated'] ?? 0}'),
                    Text(
                      'Fel: ${((preview['errors'] as List?) ?? const []).length}',
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Avbryt'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Importera'),
                ),
              ],
            ),
          ) ??
          false;

      if (!confirmed) return;

      final response = await ApiService.importVehiclesSpreadsheet(
        widget.token,
        bytes,
        file.name,
      );

      if (!mounted) return;
      await _refresh();
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: const Color(0xFF171717),
          title: const Text('Fordonsimport klar'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(response['message']?.toString() ?? 'Importen är klar.'),
                  const SizedBox(height: 12),
                  Text('Skapade: ${response['created'] ?? 0}'),
                  Text('Uppdaterade: ${response['updated'] ?? 0}'),
                  Text(
                    'Fel: ${((response['errors'] as List?) ?? const []).length}',
                  ),
                  const SizedBox(height: 12),
                  ...(((response['errors'] as List?) ?? const [])
                      .take(10)
                      .map(
                        (item) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            'Rad ${item['row']}: ${item['message']}',
                            style: const TextStyle(color: Colors.orangeAccent),
                          ),
                        ),
                      )),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Stäng'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Kunde inte importera fordon: $e')),
      );
    }
  }

  Future<void> _showVehicleDialog({Map<String, dynamic>? vehicle}) async {
    final isEdit = vehicle != null;
    final registrationController = TextEditingController(
      text: vehicle?['registration_number']?.toString() ?? '',
    );
    final vehicleIdController = TextEditingController(
      text: vehicle?['vehicle_id']?.toString() ?? '',
    );
    final brandController = TextEditingController(
      text: vehicle?['brand']?.toString() ?? '',
    );
    final modelController = TextEditingController(
      text: vehicle?['model']?.toString() ?? '',
    );
    final yearController = TextEditingController(
      text: vehicle?['year']?.toString() ?? '',
    );
    final kilometerController = TextEditingController(
      text: vehicle?['kilometer']?.toString() ?? '0',
    );
    final operatingHoursController = TextEditingController(
      text: vehicle?['operating_hours']?.toString() ?? '',
    );
    final vinController = TextEditingController(
      text: vehicle?['vin']?.toString() ?? '',
    );
    final notesController = TextEditingController(
      text: vehicle?['notes']?.toString() ?? '',
    );
    final axle1Controller = TextEditingController(
      text: vehicle?['axle_1_serial']?.toString() ?? '',
    );
    final axle2Controller = TextEditingController(
      text: vehicle?['axle_2_serial']?.toString() ?? '',
    );
    final axle3Controller = TextEditingController(
      text: vehicle?['axle_3_serial']?.toString() ?? '',
    );
    final axle4Controller = TextEditingController(
      text: vehicle?['axle_4_serial']?.toString() ?? '',
    );
    final axle5Controller = TextEditingController(
      text: vehicle?['axle_5_serial']?.toString() ?? '',
    );
    String selectedType = vehicle?['type']?.toString() ?? 'lastbil';
    String selectedStatus = vehicle?['status']?.toString() ?? 'ok';
    String dialogError = '';
    bool isSaving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            Future<void> save() async {
              if (registrationController.text.trim().isEmpty ||
                  brandController.text.trim().isEmpty ||
                  modelController.text.trim().isEmpty) {
                setModalState(() {
                  dialogError = 'Fyll i registreringsnummer, märke och modell.';
                });
                return;
              }

              setModalState(() {
                isSaving = true;
                dialogError = '';
              });

              try {
                if (isEdit) {
                  await ApiService.updateVehicle(
                    widget.token,
                    int.parse(vehicle['id'].toString()),
                    registrationNumber: registrationController.text.trim(),
                    internalVehicleId: vehicleIdController.text.trim().isEmpty
                        ? null
                        : vehicleIdController.text.trim(),
                    brand: brandController.text.trim(),
                    model: modelController.text.trim(),
                    type: selectedType,
                    kilometer: _showsKilometer(selectedType)
                        ? (int.tryParse(kilometerController.text.trim()) ?? 0)
                        : 0,
                    operatingHours: _showsOperatingHours(selectedType)
                        ? (operatingHoursController.text.trim().isEmpty
                              ? null
                              : int.tryParse(
                                  operatingHoursController.text.trim(),
                                ))
                        : null,
                    year: yearController.text.trim().isEmpty
                        ? null
                        : int.tryParse(yearController.text.trim()),
                    vin: vinController.text.trim().isEmpty
                        ? null
                        : vinController.text.trim(),
                    notes: notesController.text.trim().isEmpty
                        ? null
                        : notesController.text.trim(),
                    axle1Serial: axle1Controller.text.trim().isEmpty
                        ? null
                        : axle1Controller.text.trim(),
                    axle2Serial: axle2Controller.text.trim().isEmpty
                        ? null
                        : axle2Controller.text.trim(),
                    axle3Serial: axle3Controller.text.trim().isEmpty
                        ? null
                        : axle3Controller.text.trim(),
                    axle4Serial: axle4Controller.text.trim().isEmpty
                        ? null
                        : axle4Controller.text.trim(),
                    axle5Serial: axle5Controller.text.trim().isEmpty
                        ? null
                        : axle5Controller.text.trim(),
                    status: selectedStatus,
                  );
                } else {
                  await ApiService.createVehicle(
                    widget.token,
                    registrationNumber: registrationController.text.trim(),
                    vehicleId: vehicleIdController.text.trim().isEmpty
                        ? null
                        : vehicleIdController.text.trim(),
                    brand: brandController.text.trim(),
                    model: modelController.text.trim(),
                    type: selectedType,
                    kilometer: _showsKilometer(selectedType)
                        ? (int.tryParse(kilometerController.text.trim()) ?? 0)
                        : 0,
                    operatingHours: _showsOperatingHours(selectedType)
                        ? (operatingHoursController.text.trim().isEmpty
                              ? null
                              : int.tryParse(
                                  operatingHoursController.text.trim(),
                                ))
                        : null,
                    year: yearController.text.trim().isEmpty
                        ? null
                        : int.tryParse(yearController.text.trim()),
                    vin: vinController.text.trim().isEmpty
                        ? null
                        : vinController.text.trim(),
                    notes: notesController.text.trim().isEmpty
                        ? null
                        : notesController.text.trim(),
                    axle1Serial: axle1Controller.text.trim().isEmpty
                        ? null
                        : axle1Controller.text.trim(),
                    axle2Serial: axle2Controller.text.trim().isEmpty
                        ? null
                        : axle2Controller.text.trim(),
                    axle3Serial: axle3Controller.text.trim().isEmpty
                        ? null
                        : axle3Controller.text.trim(),
                    axle4Serial: axle4Controller.text.trim().isEmpty
                        ? null
                        : axle4Controller.text.trim(),
                    axle5Serial: axle5Controller.text.trim().isEmpty
                        ? null
                        : axle5Controller.text.trim(),
                    status: selectedStatus,
                  );
                }

                if (!mounted) return;
                Navigator.pop(dialogContext);
                ScaffoldMessenger.of(this.context).showSnackBar(
                  SnackBar(
                    content: Text(
                      isEdit ? 'Fordonet uppdaterades.' : 'Fordonet skapades.',
                    ),
                  ),
                );
                await _refresh();
              } catch (e) {
                setModalState(() {
                  dialogError = '$e';
                  isSaving = false;
                });
              }
            }

            return AlertDialog(
              backgroundColor: const Color(0xFF1A1A1A),
              title: Text(isEdit ? 'Ändra fordon' : 'Lägg till fordon'),
              content: SizedBox(
                width: 560,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: registrationController,
                        decoration: const InputDecoration(
                          labelText: 'Registreringsnummer',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: vehicleIdController,
                        decoration: const InputDecoration(
                          labelText: 'Internt fordons-id',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: brandController,
                        decoration: const InputDecoration(labelText: 'Märke'),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: modelController,
                        decoration: const InputDecoration(labelText: 'Modell'),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: yearController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Årsmodell',
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: selectedType,
                        decoration: const InputDecoration(labelText: 'Typ'),
                        items: _typeLabels.entries
                            .where((entry) => entry.key != 'alla')
                            .map(
                              (entry) => DropdownMenuItem(
                                value: entry.key,
                                child: Text(entry.value),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          if (value == null) return;
                          setModalState(() {
                            selectedType = value;
                          });
                        },
                      ),
                      if (_showsKilometer(selectedType)) ...[
                        const SizedBox(height: 12),
                        TextField(
                          controller: kilometerController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Kilometer',
                          ),
                        ),
                      ],
                      if (_showsOperatingHours(selectedType)) ...[
                        const SizedBox(height: 12),
                        TextField(
                          controller: operatingHoursController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Drifttimmar',
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      TextField(
                        controller: vinController,
                        decoration: const InputDecoration(
                          labelText: 'VIN / chassinummer',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: notesController,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Anteckningar',
                        ),
                      ),
                      if (selectedType == 'släp') ...[
                        const SizedBox(height: 12),
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Axelserienummer',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: axle1Controller,
                          decoration: const InputDecoration(
                            labelText: 'Axel 1 serienummer',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: axle2Controller,
                          decoration: const InputDecoration(
                            labelText: 'Axel 2 serienummer',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: axle3Controller,
                          decoration: const InputDecoration(
                            labelText: 'Axel 3 serienummer',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: axle4Controller,
                          decoration: const InputDecoration(
                            labelText: 'Axel 4 serienummer',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: axle5Controller,
                          decoration: const InputDecoration(
                            labelText: 'Axel 5 serienummer',
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: selectedStatus,
                        decoration: const InputDecoration(labelText: 'Status'),
                        items: _statusLabels.entries
                            .where((entry) => entry.key != 'alla')
                            .map(
                              (entry) => DropdownMenuItem(
                                value: entry.key,
                                child: Text(entry.value),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          if (value == null) return;
                          setModalState(() {
                            selectedStatus = value;
                          });
                        },
                      ),
                      if (dialogError.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text(
                          dialogError,
                          style: const TextStyle(color: Colors.redAccent),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving
                      ? null
                      : () => Navigator.pop(dialogContext),
                  child: const Text('Avbryt'),
                ),
                ElevatedButton(
                  onPressed: isSaving ? null : save,
                  child: isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(isEdit ? 'Spara ändringar' : 'Skapa fordon'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _toggleArchive(Map<String, dynamic> vehicle) async {
    final registration = vehicle['registration_number']?.toString() ?? 'Fordon';
    final isArchived = _isArchived(vehicle);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        title: Text(isArchived ? 'Återställ fordon' : 'Arkivera fordon'),
        content: Text(
          isArchived
              ? 'Vill du återställa $registration från arkivet så att det syns som aktivt fordon igen?'
              : 'Vill du arkivera $registration? Fordonet finns kvar med historik men döljs från vanliga fordonslistan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Avbryt'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(isArchived ? 'Återställ' : 'Arkivera'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      if (isArchived) {
        await ApiService.unarchiveVehicle(
          widget.token,
          int.parse(vehicle['id'].toString()),
        );
      } else {
        await ApiService.archiveVehicle(
          widget.token,
          int.parse(vehicle['id'].toString()),
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isArchived
                ? '$registration återställdes.'
                : '$registration arkiverades.',
          ),
        ),
      );
      await _refresh();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _confirmDeleteVehicle(Map<String, dynamic> vehicle) async {
    final registration = vehicle['registration_number']?.toString() ?? 'Fordon';
    final reportCount = _readInt(vehicle, 'total_reports_count');
    final serviceCount = _readInt(vehicle, 'total_services_count');
    final historyCount = _readInt(vehicle, 'total_history_count');
    final hasRelatedData =
        reportCount > 0 || serviceCount > 0 || historyCount > 0;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        title: const Text('Ta bort fordon permanent'),
        content: Text(
          hasRelatedData
              ? '$registration har kopplad historik eller rapporter och bör arkiveras istället för att tas bort permanent.'
              : 'Vill du verkligen ta bort $registration permanent? Detta går inte att ångra.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Avbryt'),
          ),
          if (!hasRelatedData)
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Ta bort permanent'),
            ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await ApiService.deleteVehicle(
        widget.token,
        int.parse(vehicle['id'].toString()),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$registration togs bort permanent.')),
      );
      await _refresh();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'ok':
        return Colors.green;
      case 'fault':
        return Colors.orange;
      case 'service':
      case 'workshop':
        return Colors.blue;
      case 'do_not_use':
        return Colors.redAccent;
      default:
        return Colors.grey;
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'fault':
        return 'Fel';
      case 'service':
        return 'Service';
      case 'workshop':
        return 'Verkstad';
      case 'do_not_use':
        return 'Kör ej';
      case 'ok':
        return 'OK';
      default:
        return status.toUpperCase();
    }
  }

  Widget _buildToolbar() {
    final isCompactMobile = MediaQuery.of(context).size.width < 920;

    Widget filters() => Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        SizedBox(
          width: isCompactMobile ? double.infinity : 220,
          child: DropdownButtonFormField<String>(
            initialValue: selectedType,
            decoration: const InputDecoration(labelText: 'Typ'),
            items: _typeLabels.entries
                .map(
                  (entry) => DropdownMenuItem(
                    value: entry.key,
                    child: Text(entry.value),
                  ),
                )
                .toList(),
            onChanged: (value) {
              if (value == null) return;
              setState(() => selectedType = value);
              _loadVehicles();
            },
          ),
        ),
        SizedBox(
          width: isCompactMobile ? double.infinity : 220,
          child: DropdownButtonFormField<String>(
            initialValue: selectedStatus,
            decoration: const InputDecoration(labelText: 'Status'),
            items: _statusLabels.entries
                .map(
                  (entry) => DropdownMenuItem(
                    value: entry.key,
                    child: Text(entry.value),
                  ),
                )
                .toList(),
            onChanged: (value) {
              if (value == null) return;
              setState(() => selectedStatus = value);
              _loadVehicles();
            },
          ),
        ),
        SizedBox(
          width: isCompactMobile ? double.infinity : 220,
          child: DropdownButtonFormField<String>(
            initialValue: selectedSort,
            decoration: const InputDecoration(labelText: 'Sortera efter'),
            items: _sortLabels.entries
                .map(
                  (entry) => DropdownMenuItem(
                    value: entry.key,
                    child: Text(entry.value),
                  ),
                )
                .toList(),
            onChanged: (value) {
              if (value == null) return;
              setState(() => selectedSort = value);
              _loadVehicles();
            },
          ),
        ),
        FilterChip(
          label: Text(sortDescending ? 'Fallande' : 'Stigande'),
          selected: sortDescending,
          onSelected: (value) {
            setState(() => sortDescending = value);
            _loadVehicles();
          },
        ),
        FilterChip(
          label: const Text('Visa arkiverade också'),
          selected: includeArchived,
          onSelected: (value) {
            setState(() => includeArchived = value);
            _loadVehicles();
          },
        ),
        OutlinedButton.icon(
          onPressed: () {
            _searchController.clear();
            setState(() {
              selectedType = 'alla';
              selectedStatus = 'alla';
              selectedSort = 'registration_number';
              sortDescending = false;
              includeArchived = true;
            });
            _loadVehicles();
          },
          icon: const Icon(Icons.filter_alt_off_outlined),
          label: const Text('Rensa filter'),
        ),
      ],
    );

    return Container(
      padding: EdgeInsets.all(isCompactMobile ? 10 : 12),
      decoration: BoxDecoration(
        color: const Color(0xFF171717),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Sök eller filtrera fordon för att ändra, arkivera eller lägga till.',
            style: TextStyle(
              color: Colors.white70,
              height: 1.25,
              fontSize: isCompactMobile ? 13 : 14,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _searchController,
            onChanged: _onSearchChanged,
            decoration: InputDecoration(
              hintText: 'Sök fordon',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchController.text.isEmpty
                  ? null
                  : IconButton(
                      onPressed: () {
                        _searchController.clear();
                        _loadVehicles();
                      },
                      icon: const Icon(Icons.clear),
                    ),
            ),
          ),
          const SizedBox(height: 10),
          if (isCompactMobile)
            OutlinedButton.icon(
              onPressed: () =>
                  setState(() => _toolbarExpanded = !_toolbarExpanded),
              icon: Icon(
                _toolbarExpanded ? Icons.expand_less : Icons.expand_more,
              ),
              label: Text(_toolbarExpanded ? 'Dölj filter' : 'Visa filter'),
            ),
          if (!isCompactMobile || _toolbarExpanded) ...[
            if (isCompactMobile) const SizedBox(height: 10),
            filters(),
          ],
        ],
      ),
    );
  }

  Widget _buildTypeHeader(String type) {
    final normalized = normalizeVehicleType(type);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 4),
      child: Row(
        children: [
          Icon(vehicleTypeIcon(normalized), color: accent, size: 18),
          const SizedBox(width: 8),
          Text(
            vehicleTypeLabel(normalized, plural: false),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _buildVehicleManageCard(Map<String, dynamic> vehicle) {
    final registration = vehicle['registration_number']?.toString() ?? '-';
    final subtitle = [
      vehicle['brand']?.toString() ?? '',
      vehicle['model']?.toString() ?? '',
      vehicle['type']?.toString() ?? '',
      if ((vehicle['vehicle_id']?.toString() ?? '').isNotEmpty)
        'Id ${vehicle['vehicle_id']}',
    ].where((part) => part.isNotEmpty).join(' • ');
    final status = vehicle['status']?.toString() ?? 'ok';
    final openReports = _readInt(vehicle, 'open_reports_count');
    final plannedServices = _readInt(vehicle, 'planned_services_count');
    final totalReports = _readInt(vehicle, 'total_reports_count');
    final totalServices = _readInt(vehicle, 'total_services_count');
    final totalHistory = _readInt(vehicle, 'total_history_count');
    final archived = _isArchived(vehicle);
    final type = normalizeVehicleType(vehicle['type']);

    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _showVehicleDialog(vehicle: vehicle),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 9, 6, 9),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 30,
                width: 30,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(vehicleTypeIcon(type), color: accent, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            registration,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (archived) _pill('Arkiverad', Colors.blueGrey),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white70,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: _statusColor(status).withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            _statusLabel(status),
                            style: TextStyle(
                              color: _statusColor(status),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        if (openReports > 0)
                          _pill('$openReports öppna fel', Colors.orange),
                        if (plannedServices > 0)
                          _pill(
                            '$plannedServices planerad service',
                            Colors.blue,
                          ),
                        if (totalReports > 0 ||
                            totalServices > 0 ||
                            totalHistory > 0)
                          _pill('Har historik', Colors.white70),
                      ],
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'edit') {
                    _showVehicleDialog(vehicle: vehicle);
                  } else if (value == 'archive') {
                    _toggleArchive(vehicle);
                  } else if (value == 'delete') {
                    _confirmDeleteVehicle(vehicle);
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'edit',
                    child: Text('Ändra fordon'),
                  ),
                  PopupMenuItem(
                    value: 'archive',
                    child: Text(
                      archived ? 'Återställ från arkiv' : 'Arkivera fordon',
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'delete',
                    child: Text('Ta bort permanent'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const BrandAppBarTitle(
          title: 'Fordonshantering',
          subtitle: 'Redigera, arkivera och lägg till',
        ),
        actions: [
          IconButton(
            onPressed: _pickAndImportVehicles,
            icon: const Icon(Icons.upload_file_outlined),
            tooltip: 'Importera Excel',
          ),
          IconButton(
            onPressed: () => _showVehicleDialog(),
            icon: const Icon(Icons.add_circle_outline),
            tooltip: 'Lägg till fordon',
          ),
          AppTopMenuActions(
            token: widget.token,
            onOpenHome: (user) async {
              if (user == null) return;
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      DashboardScreen(token: widget.token, currentUser: user),
                ),
                (route) => false,
              );
            },
            onOpenNotifications: (_) async => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => NotificationsScreen(token: widget.token),
              ),
            ),
            onOpenMyReports: (_) async => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => MyReportsScreen(token: widget.token),
              ),
            ),
            onOpenQuickReport: (_) async => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => QuickReportScreen(token: widget.token),
              ),
            ),
            onOpenWorkshopBoard: (_) async => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => WorkshopBoardScreen(token: widget.token),
              ),
            ),
            onOpenManageVehicles: (_) async {},
            onOpenProfileSettings: (_) async => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ProfileSettingsScreen(token: widget.token),
              ),
            ),
            onRefresh: (_) => _refresh(),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: isLoading
            ? const Center(child: CircularProgressIndicator())
            : error.isNotEmpty
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(24),
                children: [
                  const SizedBox(height: 80),
                  const Center(child: Text('Kunde inte hämta fordon')),
                  const SizedBox(height: 8),
                  Text(error, textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _refresh,
                    child: const Text('Försök igen'),
                  ),
                ],
              )
            : ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                itemCount: vehicles.length + 1,
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _buildToolbar(),
                    );
                  }

                  final vehicle = Map<String, dynamic>.from(
                    vehicles[index - 1] as Map,
                  );
                  final currentType = vehicle['type']?.toString() ?? '';
                  final previousType = index > 1
                      ? (vehicles[index - 2] as Map)['type']?.toString() ?? ''
                      : '';

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (index == 1 || currentType != previousType)
                        _buildTypeHeader(currentType),
                      _buildVehicleManageCard(vehicle),
                    ],
                  );
                },
              ),
      ),
      floatingActionButton: MediaQuery.of(context).size.width < 720
          ? FloatingActionButton(
              onPressed: () => _showVehicleDialog(),
              backgroundColor: accent,
              foregroundColor: Colors.black,
              child: const Icon(Icons.add_road),
            )
          : FloatingActionButton.extended(
              onPressed: () => _showVehicleDialog(),
              backgroundColor: accent,
              foregroundColor: Colors.black,
              icon: const Icon(Icons.add_road),
              label: const Text('Nytt fordon'),
            ),
    );
  }

  Widget _pill(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontWeight: FontWeight.bold),
      ),
    );
  }
}
