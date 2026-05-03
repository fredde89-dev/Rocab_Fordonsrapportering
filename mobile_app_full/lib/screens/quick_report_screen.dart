import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../api_service.dart';
import '../widgets/app_branding.dart';
import 'workshop_board_screen.dart';
import 'manage_vehicles_screen.dart';
import 'profile_settings_screen.dart';
import 'notifications_screen.dart';
import 'my_reports_screen.dart';
import 'dashboard_screen.dart';
import '../widgets/top_nav_actions.dart';

class QuickReportScreen extends StatefulWidget {
  final String token;
  final int? initialVehicleId;
  final String? initialRegistrationNumber;

  const QuickReportScreen({
    super.key,
    required this.token,
    this.initialVehicleId,
    this.initialRegistrationNumber,
  });

  @override
  State<QuickReportScreen> createState() => _QuickReportScreenState();
}

class _QuickReportScreenState extends State<QuickReportScreen> {
  final TextEditingController _descriptionController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  List<Map<String, dynamic>> _vehicles = const [];
  Map<String, dynamic>? _selectedVehicle;
  final List<XFile> _selectedImages = [];

  bool _loadingVehicles = true;
  bool _submitting = false;
  String _selectedCategory = 'bromsar';
  String _message = '';

  @override
  void initState() {
    super.initState();
    _loadVehicles();
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _loadVehicles() async {
    setState(() {
      _loadingVehicles = true;
      _message = '';
    });

    try {
      final data = await ApiService.getVehicles(
        widget.token,
        sortBy: 'registration_number',
      );
      final vehicles = data
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();

      Map<String, dynamic>? selected;
      if (widget.initialVehicleId != null) {
        for (final vehicle in vehicles) {
          final id = int.tryParse(vehicle['id']?.toString() ?? '');
          if (id == widget.initialVehicleId) {
            selected = vehicle;
            break;
          }
        }
      } else if ((widget.initialRegistrationNumber ?? '').trim().isNotEmpty) {
        final wanted = widget.initialRegistrationNumber!.trim().toLowerCase();
        for (final vehicle in vehicles) {
          if ((vehicle['registration_number']?.toString().toLowerCase() ??
                  '') ==
              wanted) {
            selected = vehicle;
            break;
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _vehicles = vehicles;
        _selectedVehicle = selected;
        _loadingVehicles = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingVehicles = false;
        _message = 'Kunde inte hämta fordon: $e';
      });
    }
  }

  String _vehicleLabel(Map<String, dynamic> vehicle) {
    final registration = vehicle['registration_number']?.toString() ?? '-';
    final brand = vehicle['brand']?.toString() ?? '';
    final model = vehicle['model']?.toString() ?? '';
    return '$registration • $brand $model'.trim();
  }

  String _vehicleSearchText(Map<String, dynamic> vehicle) {
    return [
      vehicle['registration_number']?.toString() ?? '',
      vehicle['brand']?.toString() ?? '',
      vehicle['model']?.toString() ?? '',
      vehicle['vehicle_id']?.toString() ?? '',
      vehicle['vin']?.toString() ?? '',
      vehicle['type']?.toString() ?? '',
    ].join(' ').toLowerCase();
  }

  static const Map<String, int> _typeOrder = {
    'lastbil': 0,
    'släp': 1,
    'maskin': 2,
    'personbil': 3,
    'lastväxlarflak': 4,
    'redskap': 5,
  };

  static const Map<String, String> _pickerTypeLabels = {
    'alla': 'Alla',
    'lastbil': 'Lastbil',
    'släp': 'Släp',
    'maskin': 'Maskin',
    'personbil': 'Personbil',
    'lastväxlarflak': 'Flak',
    'redskap': 'Redskap',
  };

  IconData _iconForVehicleType(String type) {
    switch (type) {
      case 'maskin':
        return Icons.precision_manufacturing_outlined;
      case 'släp':
        return Icons.rv_hookup_outlined;
      case 'lastväxlarflak':
        return Icons.move_to_inbox_outlined;
      case 'personbil':
        return Icons.directions_car_outlined;
      case 'redskap':
        return Icons.handyman_outlined;
      default:
        return Icons.local_shipping_outlined;
    }
  }

  Future<void> _openVehiclePicker() async {
    if (_vehicles.isEmpty) return;

    final selected = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final searchController = TextEditingController(
          text: _selectedVehicle?['registration_number']?.toString() ?? '',
        );
        var filtered = List<Map<String, dynamic>>.from(_vehicles);
        var selectedType = 'alla';

        return StatefulBuilder(
          builder: (context, setModalState) {
            void applyFilter(String value) {
              final query = value.trim().toLowerCase();
              setModalState(() {
                filtered =
                    _vehicles.where((vehicle) {
                      final type = vehicle['type']?.toString() ?? '';
                      final typeMatches =
                          selectedType == 'alla' || type == selectedType;
                      final queryMatches =
                          query.isEmpty ||
                          _vehicleSearchText(vehicle).contains(query);
                      return typeMatches && queryMatches;
                    }).toList()..sort((a, b) {
                      final typeCompare = (_typeOrder[a['type']] ?? 99)
                          .compareTo(_typeOrder[b['type']] ?? 99);
                      if (typeCompare != 0) return typeCompare;
                      return (a['registration_number']?.toString() ?? '')
                          .compareTo(
                            b['registration_number']?.toString() ?? '',
                          );
                    });
              });
            }

            return DraggableScrollableSheet(
              initialChildSize: 0.78,
              minChildSize: 0.55,
              maxChildSize: 0.94,
              expand: false,
              builder: (_, controller) {
                return Container(
                  decoration: const BoxDecoration(
                    color: Color(0xFF111111),
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(28),
                    ),
                  ),
                  child: Column(
                    children: [
                      const SizedBox(height: 12),
                      Container(
                        width: 54,
                        height: 5,
                        decoration: BoxDecoration(
                          color: Colors.white24,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Välj fordon',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: () => Navigator.pop(context),
                              icon: const Icon(Icons.close),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                        child: TextField(
                          controller: searchController,
                          autofocus: true,
                          onChanged: applyFilter,
                          decoration: const InputDecoration(
                            labelText: 'Sök regnummer eller fordon',
                            hintText: 'Exempel: YEM194 eller Scania',
                            prefixIcon: Icon(Icons.search),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: _pickerTypeLabels.entries.map((entry) {
                              final selected = selectedType == entry.key;
                              return Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text(entry.value),
                                  selected: selected,
                                  onSelected: (_) {
                                    selectedType = entry.key;
                                    applyFilter(searchController.text);
                                  },
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                      Expanded(
                        child: filtered.isEmpty
                            ? const Center(
                                child: Text('Inga fordon matchar sökningen.'),
                              )
                            : ListView.builder(
                                controller: controller,
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  0,
                                  16,
                                  24,
                                ),
                                itemCount: filtered.length,
                                itemBuilder: (context, index) {
                                  final vehicle = filtered[index];
                                  final selectedId = _selectedVehicle?['id']
                                      ?.toString();
                                  final isSelected =
                                      selectedId == vehicle['id']?.toString();
                                  final type =
                                      vehicle['type']?.toString() ?? '';
                                  final previousType = index > 0
                                      ? filtered[index - 1]['type']
                                                ?.toString() ??
                                            ''
                                      : '';

                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        if (index == 0 || type != previousType)
                                          Padding(
                                            padding: const EdgeInsets.fromLTRB(
                                              4,
                                              8,
                                              4,
                                              10,
                                            ),
                                            child: Text(
                                              _pickerTypeLabels[type] ?? type,
                                              style: const TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        Material(
                                          color: isSelected
                                              ? const Color.fromARGB(
                                                  255,
                                                  255,
                                                  106,
                                                  0,
                                                ).withValues(alpha: 0.14)
                                              : const Color(0xFF171717),
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                          child: InkWell(
                                            borderRadius: BorderRadius.circular(
                                              16,
                                            ),
                                            onTap: () =>
                                                Navigator.pop(context, vehicle),
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 12,
                                                    vertical: 10,
                                                  ),
                                              child: Row(
                                                children: [
                                                  Container(
                                                    width: 42,
                                                    height: 42,
                                                    decoration: BoxDecoration(
                                                      color:
                                                          const Color.fromARGB(
                                                            255,
                                                            255,
                                                            106,
                                                            0,
                                                          ).withValues(
                                                            alpha: 0.12,
                                                          ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            12,
                                                          ),
                                                    ),
                                                    child: Icon(
                                                      _iconForVehicleType(type),
                                                      color:
                                                          const Color.fromARGB(
                                                            255,
                                                            255,
                                                            106,
                                                            0,
                                                          ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 12),
                                                  Expanded(
                                                    child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        Text(
                                                          vehicle['registration_number']
                                                                  ?.toString() ??
                                                              '-',
                                                          style:
                                                              const TextStyle(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .bold,
                                                              ),
                                                        ),
                                                        const SizedBox(
                                                          height: 4,
                                                        ),
                                                        Text(
                                                          '${vehicle['brand'] ?? ''} ${vehicle['model'] ?? ''} • ${_pickerTypeLabels[type] ?? type}',
                                                          style:
                                                              const TextStyle(
                                                                color: Colors
                                                                    .white70,
                                                              ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                  if (isSelected)
                                                    const Icon(
                                                      Icons.check_circle,
                                                      color: Color.fromARGB(
                                                        255,
                                                        255,
                                                        106,
                                                        0,
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );

    if (selected == null || !mounted) return;
    setState(() {
      _selectedVehicle = selected;
    });
  }

  Future<void> _pickImages() async {
    final picked = await _picker.pickMultiImage();
    if (picked.isEmpty || !mounted) return;
    setState(() {
      _selectedImages.addAll(picked);
    });
  }

  Future<void> _takePhoto() async {
    final picked = await _picker.pickImage(source: ImageSource.camera);
    if (picked == null || !mounted) return;
    setState(() {
      _selectedImages.add(picked);
    });
  }

  Future<void> _submit() async {
    final vehicleId = int.tryParse(_selectedVehicle?['id']?.toString() ?? '');
    if (vehicleId == null) {
      setState(() {
        _message = 'Välj ett fordon först.';
      });
      return;
    }
    if (_descriptionController.text.trim().isEmpty) {
      setState(() {
        _message = 'Skriv en tydlig beskrivning av felet.';
      });
      return;
    }

    setState(() {
      _submitting = true;
      _message = '';
    });

    try {
      final report = await ApiService.reportIssue(
        vehicleId,
        _selectedCategory,
        _descriptionController.text.trim(),
        widget.token,
      );
      final reportId = report['id'] as int;

      for (final image in _selectedImages) {
        final bytes = await image.readAsBytes();
        await ApiService.uploadReportImage(
          reportId,
          bytes,
          image.name,
          widget.token,
        );
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Felrapport skickad för ${_selectedVehicle?['registration_number'] ?? ''}.',
          ),
        ),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _message = 'Kunde inte skicka rapporten: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _submitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const BrandAppBarTitle(
          title: 'Rapportera fel',
          subtitle: 'Snabb rapportering',
        ),
        actions: [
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
            onOpenQuickReport: (_) async {},
            onOpenWorkshopBoard: (_) async => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => WorkshopBoardScreen(token: widget.token),
              ),
            ),
            onOpenManageVehicles: (_) async => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ManageVehiclesScreen(token: widget.token),
              ),
            ),
            onOpenProfileSettings: (_) async => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ProfileSettingsScreen(token: widget.token),
              ),
            ),
            onRefresh: (_) => _loadVehicles(),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadVehicles,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
          children: [
            if (_loadingVehicles) ...[
              const LinearProgressIndicator(),
              const SizedBox(height: 16),
            ],
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: _loadingVehicles ? null : _openVehiclePicker,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF141414),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFF2A2A2A)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.search, color: Colors.white70),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Fordon',
                            style: TextStyle(
                              color: Colors.white60,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _selectedVehicle == null
                                ? 'Tryck för att välja regnummer'
                                : _vehicleLabel(_selectedVehicle!),
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: _selectedVehicle == null
                                  ? Colors.white70
                                  : Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_selectedVehicle != null)
                      IconButton(
                        onPressed: () =>
                            setState(() => _selectedVehicle = null),
                        icon: const Icon(Icons.close),
                        tooltip: 'Rensa fordon',
                      )
                    else
                      const Icon(Icons.arrow_drop_down),
                  ],
                ),
              ),
            ),
            if (_selectedVehicle != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF171717),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white10),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.local_shipping_outlined,
                      color: Color.fromARGB(255, 255, 106, 0),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _selectedVehicle!['registration_number']
                                    ?.toString() ??
                                '-',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${_selectedVehicle!['brand'] ?? ''} ${_selectedVehicle!['model'] ?? ''} • ${_pickerTypeLabels[_selectedVehicle!['type']?.toString() ?? ''] ?? _selectedVehicle!['type'] ?? ''}',
                            style: const TextStyle(color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _selectedCategory,
              decoration: const InputDecoration(labelText: 'Kategori'),
              items: const [
                DropdownMenuItem(value: 'motor', child: Text('Motor')),
                DropdownMenuItem(value: 'bromsar', child: Text('Bromsar')),
                DropdownMenuItem(value: 'däck', child: Text('Däck')),
                DropdownMenuItem(value: 'belysning', child: Text('Belysning')),
                DropdownMenuItem(value: 'hydraulik', child: Text('Hydraulik')),
                DropdownMenuItem(value: 'kaross', child: Text('Kaross')),
                DropdownMenuItem(
                  value: 'elektriskt',
                  child: Text('Elektriskt'),
                ),
                DropdownMenuItem(value: 'övrigt', child: Text('Övrigt')),
              ],
              onChanged: (value) {
                if (value == null) return;
                setState(() {
                  _selectedCategory = value;
                });
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descriptionController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Beskrivning',
                hintText:
                    'Beskriv felet kort och tydligt. Vad märks och när uppstår det?',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickImages,
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Lägg till bilder'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _takePhoto,
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const Text('Ta foto'),
                  ),
                ),
              ],
            ),
            if (_selectedImages.isNotEmpty) ...[
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: List.generate(_selectedImages.length, (index) {
                  final image = _selectedImages[index];
                  return Container(
                    width: 160,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF171717),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white10),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.image_outlined),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            image.name,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          onPressed: () =>
                              setState(() => _selectedImages.removeAt(index)),
                          icon: const Icon(Icons.close, size: 18),
                        ),
                      ],
                    ),
                  );
                }),
              ),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _submitting ? null : _submit,
                icon: const Icon(Icons.send_outlined),
                label: _submitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Skicka rapport'),
              ),
            ),
            if (_message.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(_message, style: const TextStyle(color: Colors.redAccent)),
            ],
          ],
        ),
      ),
    );
  }
}
