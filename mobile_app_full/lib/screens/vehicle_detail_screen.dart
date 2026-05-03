// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';

import '../api_service.dart';
import '../models/app_user.dart';
import '../models/history_entry_model.dart';
import '../models/report_model.dart';
import '../models/service_item.dart';
import '../models/vehicle_detail_model.dart';
import '../widgets/app_branding.dart';
import '../widgets/top_nav_actions.dart';
import 'report_detail_screen.dart';
import 'quick_report_screen.dart';
import 'vehicle_history_screen.dart';
import 'workshop_board_screen.dart';
import 'manage_vehicles_screen.dart';
import 'profile_settings_screen.dart';
import 'notifications_screen.dart';
import 'my_reports_screen.dart';
import 'dashboard_screen.dart';

class VehicleDetailScreen extends StatefulWidget {
  final Map<String, dynamic> vehicle;
  final String token;

  const VehicleDetailScreen({
    super.key,
    required this.vehicle,
    required this.token,
  });

  @override
  State<VehicleDetailScreen> createState() => _VehicleDetailScreenState();
}

class _VehicleDetailScreenState extends State<VehicleDetailScreen> {
  late Future<VehicleDetailModel> _vehicleFuture;
  AppUser? _currentUser;
  VehicleDetailModel? _latestDetail;
  bool _isLoadingUser = true;

  int get _vehicleId {
    final dynamic raw = widget.vehicle['id'];
    if (raw is int) return raw;
    return int.tryParse(raw?.toString() ?? '') ?? 0;
  }

  @override
  void initState() {
    super.initState();
    _vehicleFuture = ApiService.getVehicleDetail(_vehicleId, widget.token);
    _loadUser();
  }

  Future<void> _loadUser() async {
    try {
      final user = await ApiService.getCurrentUser(widget.token);
      if (!mounted) return;
      setState(() {
        _currentUser = user;
        _latestDetail = null; // Reset to ensure fresh data on next build
        _isLoadingUser = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoadingUser = false;
      });
    }
  }

  Future<void> _refresh() async {
    final future = ApiService.getVehicleDetail(_vehicleId, widget.token);
    if (!mounted) return;
    setState(() {
      _vehicleFuture = future;
    });
    await future;
  }

  String _formatDate(String value) {
    if (value.isEmpty) return '-';
    try {
      final dt = DateTime.parse(value).toLocal();
      final day = dt.day.toString().padLeft(2, '0');
      final month = dt.month.toString().padLeft(2, '0');
      final year = dt.year.toString();
      final hour = dt.hour.toString().padLeft(2, '0');
      final minute = dt.minute.toString().padLeft(2, '0');
      return '$year-$month-$day $hour:$minute';
    } catch (_) {
      return value;
    }
  }

  String _formatDateOnly(String value) {
    if (value.isEmpty) return '-';
    try {
      final dt = DateTime.parse(value).toLocal();
      final day = dt.day.toString().padLeft(2, '0');
      final month = dt.month.toString().padLeft(2, '0');
      final year = dt.year.toString();
      return '$year-$month-$day';
    } catch (_) {
      return value;
    }
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'ok':
        return Colors.green;
      case 'fault':
        return const Color.fromARGB(255, 255, 106, 0);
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
    switch (status.toLowerCase()) {
      case 'ok':
        return 'OK';
      case 'fault':
        return 'Fel';
      case 'service':
        return 'Service';
      case 'workshop':
        return 'Verkstad';
      case 'do_not_use':
        return 'Kör ej';
      default:
        return status;
    }
  }

  Color _reportStatusColor(String status) {
    switch (status) {
      case 'new':
        return const Color.fromARGB(255, 255, 106, 0);
      case 'in_progress':
      case 'påbörjad':
        return Colors.blue;
      case 'waiting_parts':
        return Colors.deepPurpleAccent;
      case 'done':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  String _reportStatusLabel(String status) {
    switch (status) {
      case 'new':
        return 'Ny';
      case 'in_progress':
      case 'påbörjad':
        return 'Påbörjad';
      case 'waiting_parts':
        return 'Väntar delar';
      case 'done':
      case 'klar':
        return 'Klar';
      default:
        return status;
    }
  }

  Color _serviceStatusColor(String status) {
    switch (status) {
      case 'planned':
        return const Color.fromARGB(255, 255, 106, 0);
      case 'done':
        return Colors.green;
      case 'cancelled':
        return Colors.redAccent;
      default:
        return Colors.grey;
    }
  }

  String _serviceStatusLabel(String status) {
    switch (status) {
      case 'planned':
        return 'Planerad';
      case 'done':
        return 'Utförd';
      case 'cancelled':
        return 'Avbokad';
      default:
        return status;
    }
  }

  String _serviceTypeLabel(String type) {
    switch (type) {
      case 'service':
        return 'Service';
      case 'inspection':
        return 'Besiktning';
      case 'workshop':
        return 'Verkstad';
      case 'repair':
        return 'Reparation';
      case 'other':
        return 'Övrigt';
      default:
        return type;
    }
  }

  String _dueLabel(ServiceItem service) {
    switch (service.triggerType) {
      case 'date':
        return 'Datum: ${_formatDateOnly(service.date)}';
      case 'kilometer':
        return 'Vid ${service.dueKilometer} km';
      case 'operating_hours':
        return 'Vid ${service.dueOperatingHours} drifttimmar';
      default:
        return '-';
    }
  }

  bool _showsKilometer(String type) => type == 'lastbil' || type == 'personbil';

  bool _showsOperatingHours(String type) => type == 'maskin';

  List<MapEntry<String, String>> _axleSerialEntries(VehicleDetailModel detail) {
    return [
      MapEntry('Axel 1', detail.axle1Serial),
      MapEntry('Axel 2', detail.axle2Serial),
      MapEntry('Axel 3', detail.axle3Serial),
      MapEntry('Axel 4', detail.axle4Serial),
      MapEntry('Axel 5', detail.axle5Serial),
    ].where((entry) => entry.value.trim().isNotEmpty).toList();
  }

  List<DropdownMenuItem<String>> _triggerTypeItemsForVehicle(
    String vehicleType,
  ) {
    final items = <DropdownMenuItem<String>>[
      const DropdownMenuItem(value: 'date', child: Text('Datum')),
    ];
    if (_showsKilometer(vehicleType)) {
      items.add(
        const DropdownMenuItem(value: 'kilometer', child: Text('Kilometer')),
      );
    }
    if (_showsOperatingHours(vehicleType)) {
      items.add(
        const DropdownMenuItem(
          value: 'operating_hours',
          child: Text('Drifttimmar'),
        ),
      );
    }
    return items;
  }

  bool _isDateBasedService(ServiceItem service) {
    return service.triggerType == 'date' || service.date.isNotEmpty;
  }

  Future<void> _openReport(ReportModel report) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            ReportDetailScreen(reportId: report.id, token: widget.token),
      ),
    );

    if (!mounted) return;
    await _refresh();
  }

  Future<void> _reportIssue(VehicleDetailModel detail) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => QuickReportScreen(
          token: widget.token,
          initialVehicleId: detail.id,
          initialRegistrationNumber: detail.registrationNumber,
        ),
      ),
    );

    if (result == true && mounted) {
      await _refresh();
    }
  }

  Future<void> _openHistory(VehicleDetailModel detail) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => VehicleHistoryScreen(
          vehicleId: detail.id,
          token: widget.token,
          title: detail.registrationNumber,
        ),
      ),
    );

    if (!mounted) return;
    await _refresh();
  }

  Future<void> _showCreateServiceDialog(VehicleDetailModel detail) async {
    final titleController = TextEditingController();
    final commentController = TextEditingController();
    final dueValueController = TextEditingController();

    String serviceType = 'service';
    String triggerType = _showsOperatingHours(detail.type)
        ? 'operating_hours'
        : 'date';
    DateTime? selectedDate = DateTime.now().add(const Duration(days: 14));
    bool isSaving = false;
    String error = '';

    await showDialog<void>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            Future<void> selectDate() async {
              final picked = await showDatePicker(
                context: context,
                initialDate: selectedDate ?? DateTime.now(),
                firstDate: DateTime.now().subtract(const Duration(days: 365)),
                lastDate: DateTime.now().add(const Duration(days: 3650)),
              );

              if (picked == null) return;
              setModalState(() {
                selectedDate = picked;
              });
            }

            Future<void> save() async {
              setModalState(() {
                error = '';
              });

              if (titleController.text.trim().isEmpty) {
                setModalState(() {
                  error = 'Skriv en rubrik för servicen.';
                });
                return;
              }

              String? date;
              int? dueKilometer;
              int? dueOperatingHours;

              if (triggerType == 'date') {
                if (selectedDate == null) {
                  setModalState(() {
                    error = 'Välj datum.';
                  });
                  return;
                }
                date = selectedDate!.toIso8601String().split('T').first;
              } else if (triggerType == 'kilometer') {
                dueKilometer = int.tryParse(dueValueController.text.trim());
                if (dueKilometer == null) {
                  setModalState(() {
                    error = 'Ange kilometertal.';
                  });
                  return;
                }
              } else {
                dueOperatingHours = int.tryParse(
                  dueValueController.text.trim(),
                );
                if (dueOperatingHours == null) {
                  setModalState(() {
                    error = 'Ange drifttimmar.';
                  });
                  return;
                }
              }

              setModalState(() {
                isSaving = true;
              });

              try {
                await ApiService.createService(
                  widget.token,
                  vehicleId: detail.id,
                  title: titleController.text.trim(),
                  type: serviceType,
                  triggerType: triggerType,
                  date: date,
                  dueKilometer: dueKilometer,
                  dueOperatingHours: dueOperatingHours,
                  comment: commentController.text.trim().isEmpty
                      ? null
                      : commentController.text.trim(),
                );

                if (!mounted) return;
                Navigator.pop(context);
                ScaffoldMessenger.of(this.context).showSnackBar(
                  const SnackBar(content: Text('Service planerad.')),
                );
                await _refresh();
              } catch (e) {
                setModalState(() {
                  error = '$e';
                  isSaving = false;
                });
              }
            }

            return AlertDialog(
              backgroundColor: const Color(0xFF1A1A1A),
              title: const Text('Planera service'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: titleController,
                      decoration: const InputDecoration(labelText: 'Rubrik'),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: serviceType,
                      decoration: const InputDecoration(labelText: 'Typ'),
                      items: const [
                        DropdownMenuItem(
                          value: 'service',
                          child: Text('Service'),
                        ),
                        DropdownMenuItem(
                          value: 'inspection',
                          child: Text('Besiktning'),
                        ),
                        DropdownMenuItem(
                          value: 'workshop',
                          child: Text('Verkstad'),
                        ),
                        DropdownMenuItem(
                          value: 'repair',
                          child: Text('Reparation'),
                        ),
                        DropdownMenuItem(value: 'other', child: Text('Övrigt')),
                      ],
                      onChanged: (value) {
                        if (value == null) return;
                        setModalState(() {
                          serviceType = value;
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: triggerType,
                      decoration: const InputDecoration(
                        labelText: 'Följ upp på',
                      ),
                      items: _triggerTypeItemsForVehicle(detail.type),
                      onChanged: (value) {
                        if (value == null) return;
                        setModalState(() {
                          triggerType = value;
                          dueValueController.clear();
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    if (triggerType == 'date')
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Datum'),
                        subtitle: Text(
                          selectedDate == null
                              ? 'Välj datum'
                              : selectedDate!
                                    .toIso8601String()
                                    .split('T')
                                    .first,
                        ),
                        trailing: const Icon(Icons.calendar_today_outlined),
                        onTap: selectDate,
                      )
                    else
                      TextField(
                        controller: dueValueController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: triggerType == 'kilometer'
                              ? 'Kilometertal'
                              : 'Drifttimmar',
                        ),
                      ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: commentController,
                      maxLines: 3,
                      decoration: const InputDecoration(labelText: 'Kommentar'),
                    ),
                    if (error.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        error,
                        style: const TextStyle(color: Colors.redAccent),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving ? null : () => Navigator.pop(context),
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
                      : const Text('Spara'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _showEditServiceDialog(
    VehicleDetailModel detail,
    ServiceItem service,
  ) async {
    final titleController = TextEditingController(text: service.title);
    final commentController = TextEditingController(text: service.comment);
    final dueValueController = TextEditingController(
      text: service.triggerType == 'kilometer'
          ? (service.dueKilometer > 0 ? service.dueKilometer.toString() : '')
          : service.triggerType == 'operating_hours'
          ? (service.dueOperatingHours > 0
                ? service.dueOperatingHours.toString()
                : '')
          : '',
    );

    String serviceType = service.type;
    String triggerType = _isDateBasedService(service)
        ? 'date'
        : service.triggerType;
    DateTime? selectedDate;
    try {
      selectedDate = service.date.isNotEmpty
          ? DateTime.parse(service.date)
          : DateTime.now();
    } catch (_) {
      selectedDate = DateTime.now();
    }
    bool isSaving = false;
    String error = '';

    await showDialog<void>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            Future<void> selectDate() async {
              final picked = await showDatePicker(
                context: context,
                initialDate: selectedDate ?? DateTime.now(),
                firstDate: DateTime.now().subtract(const Duration(days: 365)),
                lastDate: DateTime.now().add(const Duration(days: 3650)),
              );
              if (picked == null) return;
              setModalState(() => selectedDate = picked);
            }

            Future<void> save() async {
              setModalState(() {
                error = '';
                isSaving = true;
              });

              String? date;
              int? dueKilometer;
              int? dueOperatingHours;
              if (triggerType == 'date') {
                date = (selectedDate ?? DateTime.now())
                    .toIso8601String()
                    .split('T')
                    .first;
              } else if (triggerType == 'kilometer') {
                dueKilometer = int.tryParse(dueValueController.text.trim());
                if (dueKilometer == null) {
                  setModalState(() {
                    error = 'Ange kilometertal.';
                    isSaving = false;
                  });
                  return;
                }
              } else {
                dueOperatingHours = int.tryParse(
                  dueValueController.text.trim(),
                );
                if (dueOperatingHours == null) {
                  setModalState(() {
                    error = 'Ange drifttimmar.';
                    isSaving = false;
                  });
                  return;
                }
              }

              try {
                await ApiService.updateService(
                  widget.token,
                  service.id,
                  title: titleController.text.trim(),
                  type: serviceType,
                  triggerType: triggerType,
                  date: date,
                  dueKilometer: dueKilometer,
                  dueOperatingHours: dueOperatingHours,
                  comment: commentController.text.trim(),
                );
                if (!mounted) return;
                Navigator.pop(context);
                ScaffoldMessenger.of(this.context).showSnackBar(
                  const SnackBar(content: Text('Bokningen uppdaterades.')),
                );
                await _refresh();
              } catch (e) {
                setModalState(() {
                  error = '$e';
                  isSaving = false;
                });
              }
            }

            return AlertDialog(
              backgroundColor: const Color(0xFF1A1A1A),
              title: const Text('Ändra bokning'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: titleController,
                      decoration: const InputDecoration(labelText: 'Rubrik'),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: serviceType,
                      decoration: const InputDecoration(labelText: 'Typ'),
                      items: const [
                        DropdownMenuItem(
                          value: 'service',
                          child: Text('Service'),
                        ),
                        DropdownMenuItem(
                          value: 'inspection',
                          child: Text('Besiktning'),
                        ),
                        DropdownMenuItem(
                          value: 'workshop',
                          child: Text('Verkstad'),
                        ),
                        DropdownMenuItem(
                          value: 'repair',
                          child: Text('Reparation'),
                        ),
                        DropdownMenuItem(value: 'other', child: Text('Övrigt')),
                      ],
                      onChanged: (value) {
                        if (value == null) return;
                        setModalState(() => serviceType = value);
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: triggerType,
                      decoration: const InputDecoration(
                        labelText: 'Följ upp på',
                      ),
                      items: _triggerTypeItemsForVehicle(detail.type),
                      onChanged: (value) {
                        if (value == null) return;
                        setModalState(() {
                          triggerType = value;
                          dueValueController.clear();
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    if (triggerType == 'date')
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Datum'),
                        subtitle: Text(
                          selectedDate == null
                              ? 'Välj datum'
                              : selectedDate!
                                    .toIso8601String()
                                    .split('T')
                                    .first,
                        ),
                        trailing: const Icon(Icons.calendar_today_outlined),
                        onTap: selectDate,
                      )
                    else
                      TextField(
                        controller: dueValueController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: triggerType == 'kilometer'
                              ? 'Kilometertal'
                              : 'Drifttimmar',
                        ),
                      ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: commentController,
                      maxLines: 3,
                      decoration: const InputDecoration(labelText: 'Kommentar'),
                    ),
                    if (error.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        error,
                        style: const TextStyle(color: Colors.redAccent),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving ? null : () => Navigator.pop(context),
                  child: const Text('Avbryt'),
                ),
                ElevatedButton(
                  onPressed: isSaving ? null : save,
                  child: const Text('Spara'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _deleteService(ServiceItem service) async {
    final confirmed =
        await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            backgroundColor: const Color(0xFF1A1A1A),
            title: const Text('Ta bort bokning'),
            content: Text(
              'Vill du ta bort ${service.title.toLowerCase()} permanent?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Avbryt'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Ta bort'),
              ),
            ],
          ),
        ) ??
        false;

    if (!confirmed) return;

    try {
      await ApiService.deleteService(widget.token, service.id);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Bokningen togs bort.')));
      await _refresh();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Kunde inte ta bort bokningen: $e')),
      );
    }
  }

  Future<void> _completeService(ServiceItem service) async {
    final controller = TextEditingController();
    bool isSaving = false;
    DateTime? selectedDate;

    if (_isDateBasedService(service)) {
      try {
        selectedDate = service.date.isNotEmpty
            ? DateTime.parse(service.date)
            : DateTime.now();
      } catch (_) {
        selectedDate = DateTime.now();
      }
    }

    await showDialog<void>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            Future<void> pickDate() async {
              final initialDate = selectedDate ?? DateTime.now();
              final picked = await showDatePicker(
                context: context,
                initialDate: initialDate,
                firstDate: DateTime(2020),
                lastDate: DateTime(2100),
              );
              if (picked == null) return;
              setModalState(() {
                selectedDate = picked;
              });
            }

            Future<void> save() async {
              setModalState(() {
                isSaving = true;
              });

              try {
                await ApiService.updateService(
                  widget.token,
                  service.id,
                  status: 'done',
                  completedComment: controller.text.trim().isEmpty
                      ? null
                      : controller.text.trim(),
                  date: _isDateBasedService(service)
                      ? (selectedDate ?? DateTime.now())
                            .toIso8601String()
                            .split('T')
                            .first
                      : null,
                );

                if (!mounted) return;
                Navigator.pop(context);
                ScaffoldMessenger.of(this.context).showSnackBar(
                  const SnackBar(
                    content: Text('Servicen markerades som utförd.'),
                  ),
                );
                await _refresh();
              } catch (e) {
                setModalState(() {
                  isSaving = false;
                });
                if (!mounted) return;
                ScaffoldMessenger.of(this.context).showSnackBar(
                  SnackBar(content: Text('Kunde inte uppdatera service: $e')),
                );
              }
            }

            return AlertDialog(
              backgroundColor: const Color(0xFF1A1A1A),
              title: const Text('Markera service som utförd'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_isDateBasedService(service)) ...[
                      const Padding(
                        padding: EdgeInsets.only(bottom: 8),
                        child: Text(
                          'Datum för utförd service',
                          style: TextStyle(
                            color: Colors.white70,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: isSaving ? null : pickDate,
                        borderRadius: BorderRadius.circular(16),
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Datum',
                            prefixIcon: Icon(Icons.event_outlined),
                          ),
                          child: Text(
                            _formatDateOnly(
                              (selectedDate ?? DateTime.now())
                                  .toIso8601String(),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextField(
                      controller: controller,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Vad gjordes? (valfritt)',
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving ? null : () => Navigator.pop(context),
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
                      : const Text('Markera klar'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _cancelService(ServiceItem service) async {
    try {
      await ApiService.updateService(
        widget.token,
        service.id,
        status: 'cancelled',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Service avbokad.')));
      await _refresh();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Kunde inte avboka service: $e')));
    }
  }

  Widget _buildBadge({required String label, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _buildInfoCard(IconData icon, String label, String value) {
    final isCompactMobile = MediaQuery.of(context).size.width < 980;
    return Container(
      constraints: BoxConstraints(minHeight: isCompactMobile ? 78 : 96),
      padding: EdgeInsets.all(isCompactMobile ? 12 : 14),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: const Color.fromARGB(255, 255, 106, 0), size: 22),
          SizedBox(height: isCompactMobile ? 12 : 18),
          Text(
            label,
            style: TextStyle(
              color: Colors.white70,
              fontSize: isCompactMobile ? 10 : 12,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value.isEmpty ? '-' : value,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: isCompactMobile ? 15 : 18,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoGrid(VehicleDetailModel detail, double availableWidth) {
    final columns = availableWidth >= 1080
        ? 4
        : availableWidth >= 720
        ? 3
        : availableWidth >= 360
        ? 2
        : 1;
    final cardWidth = columns == 1
        ? availableWidth
        : (availableWidth - ((columns - 1) * 10)) / columns;

    final infoCards = <Widget>[
      if (_showsKilometer(detail.type))
        SizedBox(
          width: cardWidth,
          child: _buildInfoCard(
            Icons.speed,
            'Kilometer',
            '${detail.kilometer} km',
          ),
        ),
      if (_showsOperatingHours(detail.type))
        SizedBox(
          width: cardWidth,
          child: _buildInfoCard(
            Icons.timer_outlined,
            'Drifttimmar',
            detail.operatingHours > 0 ? '${detail.operatingHours} h' : '-',
          ),
        ),
      SizedBox(
        width: cardWidth,
        child: _buildInfoCard(
          Icons.badge_outlined,
          'Fordons-id',
          detail.vehicleId,
        ),
      ),
      SizedBox(
        width: cardWidth,
        child: _buildInfoCard(
          Icons.numbers_outlined,
          'VIN / chassi',
          detail.vin,
        ),
      ),
    ];

    return Wrap(spacing: 10, runSpacing: 10, children: infoCards);
  }

  Widget _buildAxleGrid(VehicleDetailModel detail, double availableWidth) {
    final axleEntries = _axleSerialEntries(detail);
    if (axleEntries.isEmpty) return const SizedBox.shrink();

    final columns = availableWidth >= 1080
        ? 4
        : availableWidth >= 720
        ? 3
        : availableWidth >= 360
        ? 2
        : 1;
    final cardWidth = columns == 1
        ? availableWidth
        : (availableWidth - ((columns - 1) * 10)) / columns;

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: axleEntries
          .map(
            (entry) => SizedBox(
              width: cardWidth,
              child: _buildInfoCard(
                Icons.settings_ethernet_outlined,
                entry.key,
                entry.value,
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _buildSectionTitle(
    String title, {
    VoidCallback? onPressed,
    String? actionLabel,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ),
        if (onPressed != null && actionLabel != null)
          TextButton(onPressed: onPressed, child: Text(actionLabel)),
      ],
    );
  }

  Widget _buildReportCard(ReportModel report) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openReport(report),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      report.category.toUpperCase(),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  _buildBadge(
                    label: _reportStatusLabel(report.status),
                    color: _reportStatusColor(report.status),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(report.description),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (report.assignedToName.isNotEmpty)
                    _buildBadge(
                      label: 'Ansvarig: ${report.assignedToName}',
                      color: Colors.blueGrey,
                    ),
                  if (report.imageCount > 0)
                    _buildBadge(
                      label: '${report.imageCount} bild(er)',
                      color: Colors.white70,
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Rapporterad ${_formatDate(report.createdAt)}',
                style: const TextStyle(color: Colors.white54, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildServiceCard(ServiceItem service, {bool showActions = false}) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    service.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ),
                _buildBadge(
                  label: _serviceStatusLabel(service.status),
                  color: _serviceStatusColor(service.status),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text('${_serviceTypeLabel(service.type)} • ${_dueLabel(service)}'),
            if (service.comment.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                service.comment,
                style: const TextStyle(color: Colors.white70),
              ),
            ],
            if (service.completedComment.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Utfört: ${service.completedComment}',
                style: const TextStyle(color: Colors.greenAccent),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              service.isDone
                  ? 'Slutförd ${_formatDate(service.completedAt)}'
                  : 'Skapad ${_formatDate(service.createdAt)}',
              style: const TextStyle(color: Colors.white54, fontSize: 12),
            ),
            if (showActions && service.isPlanned) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _completeService(service),
                    icon: const Icon(Icons.check_circle_outline),
                    label: const Text('Markera klar'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () =>
                        _showEditServiceDialog(_latestDetail!, service),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Ändra'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _deleteService(service),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Ta bort'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _cancelService(service),
                    icon: const Icon(Icons.cancel_outlined),
                    label: const Text('Avboka'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHistoryPreview(HistoryEntryModel item) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(item.title, style: const TextStyle(fontWeight: FontWeight.bold)),
          if (item.description.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              item.description,
              style: const TextStyle(color: Colors.white70),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            [
              if (item.performedByName.isNotEmpty) item.performedByName,
              _formatDate(item.createdAt),
            ].join(' • '),
            style: const TextStyle(color: Colors.white54, fontSize: 12),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const BrandAppBarTitle(
          title: 'Fordonsdetalj',
          subtitle: 'Status, fel och service',
        ),
        actions: [
          AppTopMenuActions(
            token: widget.token,
            currentUser: _currentUser,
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
            onRefresh: (_) => _refresh(),
          ),
        ],
      ),
      body: SelectionArea(
        child: FutureBuilder<VehicleDetailModel>(
          future: _vehicleFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done ||
                _isLoadingUser) {
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Kunde inte hämta fordonsdetalj',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Text('${snapshot.error}', textAlign: TextAlign.center),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: _refresh,
                        child: const Text('Försök igen'),
                      ),
                    ],
                  ),
                ),
              );
            }

            final detail = snapshot.data;
            if (detail == null) {
              return const Center(child: Text('Fordon hittades inte.'));
            }

            _latestDetail = detail;
            final canPlanService = _currentUser?.canPlanService ?? false;
            final canViewHistory = _currentUser?.canViewVehicleHistory ?? false;
            final summaryColor = _statusColor(detail.status);

            return LayoutBuilder(
              builder: (context, constraints) {
                final contentWidth = constraints.maxWidth > 1180
                    ? 1180.0
                    : constraints.maxWidth;

                return RefreshIndicator(
                  onRefresh: _refresh,
                  child: Center(
                    child: SizedBox(
                      width: contentWidth,
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(16),
                        children: [
                          Container(
                            padding: EdgeInsets.all(
                              contentWidth < 980 ? 12 : 16,
                            ),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF1A1A1A), Color(0xFF101010)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(color: Colors.white10),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 12,
                                  runSpacing: 12,
                                  alignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    ConstrainedBox(
                                      constraints: BoxConstraints(
                                        maxWidth: contentWidth > 700
                                            ? contentWidth - 180
                                            : contentWidth,
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            detail.registrationNumber,
                                            style: TextStyle(
                                              fontSize: contentWidth < 980
                                                  ? 20
                                                  : 24,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            [
                                                  detail.brand,
                                                  detail.model,
                                                  detail.type,
                                                  if (detail.year > 0)
                                                    detail.year.toString(),
                                                ]
                                                .where(
                                                  (part) => part.isNotEmpty,
                                                )
                                                .join(' • '),
                                            style: const TextStyle(
                                              color: Colors.white70,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    _buildBadge(
                                      label: _statusLabel(detail.status),
                                      color: summaryColor,
                                    ),
                                  ],
                                ),
                                SizedBox(height: contentWidth < 980 ? 10 : 14),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    _buildBadge(
                                      label:
                                          '${detail.openReportsCount} aktiva fel',
                                      color: const Color.fromARGB(
                                        255,
                                        255,
                                        106,
                                        0,
                                      ),
                                    ),
                                    _buildBadge(
                                      label:
                                          '${detail.plannedServicesCount} planerade service',
                                      color: Colors.blue,
                                    ),
                                    if (detail.overdueServicesCount > 0)
                                      _buildBadge(
                                        label:
                                            '${detail.overdueServicesCount} förfallna',
                                        color: Colors.redAccent,
                                      ),
                                  ],
                                ),
                                SizedBox(height: contentWidth < 980 ? 10 : 14),
                                Wrap(
                                  spacing: contentWidth < 980 ? 8 : 10,
                                  runSpacing: contentWidth < 980 ? 8 : 10,
                                  children: [
                                    ElevatedButton.icon(
                                      onPressed: () => _reportIssue(detail),
                                      icon: const Icon(
                                        Icons.report_problem_outlined,
                                      ),
                                      label: const Text('Rapportera fel'),
                                    ),
                                    if (canPlanService)
                                      OutlinedButton.icon(
                                        onPressed: () =>
                                            _showCreateServiceDialog(detail),
                                        icon: const Icon(
                                          Icons.build_circle_outlined,
                                        ),
                                        label: const Text('Planera service'),
                                      ),
                                    if (canViewHistory)
                                      OutlinedButton.icon(
                                        onPressed: () => _openHistory(detail),
                                        icon: const Icon(Icons.history),
                                        label: const Text('Full historik'),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          _buildInfoGrid(detail, contentWidth - 32),
                          if (_axleSerialEntries(detail).isNotEmpty) ...[
                            const SizedBox(height: 16),
                            _buildSectionTitle('Axelserienummer'),
                            const SizedBox(height: 8),
                            _buildAxleGrid(detail, contentWidth - 32),
                          ],
                          if (detail.notes.isNotEmpty) ...[
                            const SizedBox(height: 16),
                            _buildSectionTitle('Anteckningar'),
                            const SizedBox(height: 8),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1A1A1A),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: Colors.white10),
                              ),
                              child: Text(detail.notes),
                            ),
                          ],
                          const SizedBox(height: 18),
                          _buildSectionTitle('Aktiva felrapporter'),
                          const SizedBox(height: 8),
                          if (detail.activeReports.isEmpty)
                            const Card(
                              child: Padding(
                                padding: EdgeInsets.all(16),
                                child: Text(
                                  'Inga aktiva felrapporter just nu.',
                                ),
                              ),
                            )
                          else
                            ...detail.activeReports.map(_buildReportCard),
                          const SizedBox(height: 18),
                          _buildSectionTitle(
                            'Service & bokningar',
                            onPressed: canPlanService
                                ? () => _showCreateServiceDialog(detail)
                                : null,
                            actionLabel: canPlanService ? 'Ny service' : null,
                          ),
                          const SizedBox(height: 8),
                          if (detail.plannedServices.isEmpty)
                            const Card(
                              child: Padding(
                                padding: EdgeInsets.all(16),
                                child: Text(
                                  'Ingen planerad service finns ännu.',
                                ),
                              ),
                            )
                          else
                            ...detail.plannedServices.map(
                              (service) => _buildServiceCard(
                                service,
                                showActions: canPlanService,
                              ),
                            ),
                          if (detail.recentServices.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            _buildSectionTitle('Senast utfört'),
                            const SizedBox(height: 8),
                            ...detail.recentServices
                                .take(3)
                                .map((service) => _buildServiceCard(service)),
                          ],
                          if (canViewHistory) ...[
                            const SizedBox(height: 18),
                            _buildSectionTitle(
                              'Historik',
                              onPressed: () => _openHistory(detail),
                              actionLabel: 'Visa alla',
                            ),
                            const SizedBox(height: 8),
                            if (detail.history.isEmpty)
                              const Card(
                                child: Padding(
                                  padding: EdgeInsets.all(16),
                                  child: Text('Ingen historik ännu.'),
                                ),
                              )
                            else
                              ...detail.history
                                  .take(6)
                                  .map(_buildHistoryPreview),
                          ],
                          const SizedBox(height: 16),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
