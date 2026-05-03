// ignore_for_file: use_build_context_synchronously

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../api_service.dart';
import '../widgets/app_branding.dart';
import '../widgets/top_nav_actions.dart';
import '../models/app_user.dart';
import '../models/assignable_user.dart';
import '../models/report_model.dart';
import 'workshop_board_screen.dart';
import 'manage_vehicles_screen.dart';
import 'quick_report_screen.dart';
import 'profile_settings_screen.dart';
import 'notifications_screen.dart';
import 'my_reports_screen.dart';
import 'dashboard_screen.dart';

class ReportDetailScreen extends StatefulWidget {
  final String token;
  final int reportId;
  final ReportModel? initialReport;

  const ReportDetailScreen({
    super.key,
    required this.token,
    required this.reportId,
    this.initialReport,
  });

  @override
  State<ReportDetailScreen> createState() => _ReportDetailScreenState();
}

class _ReportDetailScreenState extends State<ReportDetailScreen> {
  late Future<ReportModel> _reportFuture;
  final ImagePicker _imagePicker = ImagePicker();
  final TextEditingController _fixDescriptionController =
      TextEditingController();

  AppUser? _currentUser;
  List<AssignableUser> _assignableUsers = const [];
  bool _isLoadingEditorContext = true;
  bool _isUploading = false;
  bool _isSavingStatus = false;

  bool _canEditReport(ReportModel report) {
    final user = _currentUser;
    if (user == null) return false;
    return user.canUpdateReportStatus || user.id == report.reportedByUserId;
  }

  bool _workshopFormInitialized = false;
  String _selectedStatus = 'new';
  int? _selectedAssignedUserId;
  String? _editorContextError;
  String _formSourceUpdatedAt = '';

  @override
  void initState() {
    super.initState();
    _reportFuture = ApiService.getReportDetail(widget.reportId, widget.token);
    _loadEditorContext();
  }

  @override
  void dispose() {
    _fixDescriptionController.dispose();
    super.dispose();
  }

  Future<void> _loadEditorContext() async {
    try {
      final user = await ApiService.getCurrentUser(widget.token);
      List<AssignableUser> assignableUsers = const [];
      String? editorContextError;

      if (user.canUpdateReportStatus) {
        try {
          assignableUsers = await ApiService.getAssignableWorkshopUsers(
            widget.token,
          );
        } catch (e) {
          editorContextError =
              'Kunde inte ladda lista över ansvariga användare just nu.';
        }
      }

      if (!mounted) return;
      setState(() {
        _currentUser = user;
        _assignableUsers = assignableUsers;
        _editorContextError = editorContextError;
        _isLoadingEditorContext = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _editorContextError = 'Kunde inte hämta användaruppgifter.';
        _isLoadingEditorContext = false;
      });
    }
  }

  Future<void> _refreshReport() async {
    final future = ApiService.getReportDetail(widget.reportId, widget.token);

    if (!mounted) return;

    setState(() {
      _reportFuture = future;
    });

    await future;
  }

  Future<void> _showEditReportDialog(ReportModel report) async {
    final categoryOptions = const [
      'motor',
      'bromsar',
      'däck',
      'belysning',
      'hydraulik',
      'kaross',
      'elektriskt',
      'övrigt',
    ];
    final descriptionController = TextEditingController(
      text: report.description,
    );
    var selectedCategory = report.category;
    var isSaving = false;
    String error = '';

    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => AlertDialog(
          backgroundColor: const Color(0xFF1A1A1A),
          title: const Text('Ändra rapport'),
          content: SizedBox(
            width: 520,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selectedCategory,
                  items: categoryOptions
                      .map(
                        (item) =>
                            DropdownMenuItem(value: item, child: Text(item)),
                      )
                      .toList(),
                  onChanged: isSaving
                      ? null
                      : (value) => setModalState(
                          () => selectedCategory = value ?? selectedCategory,
                        ),
                  decoration: const InputDecoration(labelText: 'Kategori'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descriptionController,
                  minLines: 3,
                  maxLines: 6,
                  decoration: const InputDecoration(labelText: 'Beskrivning'),
                ),
                if (error.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    error,
                    style: const TextStyle(color: Colors.orangeAccent),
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
              onPressed: isSaving
                  ? null
                  : () async {
                      final description = descriptionController.text.trim();
                      if (description.isEmpty) {
                        setModalState(() => error = 'Skriv en beskrivning.');
                        return;
                      }
                      setModalState(() {
                        isSaving = true;
                        error = '';
                      });
                      try {
                        final updated = await ApiService.updateReport(
                          widget.reportId,
                          widget.token,
                          category: selectedCategory,
                          description: description,
                        );
                        if (!mounted) return;
                        setState(
                          () => _reportFuture = Future<ReportModel>.value(
                            updated,
                          ),
                        );
                        Navigator.pop(context);
                        ScaffoldMessenger.of(this.context).showSnackBar(
                          const SnackBar(
                            content: Text('Rapporten uppdaterades.'),
                          ),
                        );
                      } catch (e) {
                        setModalState(() {
                          isSaving = false;
                          error = '$e';
                        });
                      }
                    },
              child: Text(isSaving ? 'Sparar...' : 'Spara'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteReport() async {
    final confirmed =
        await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            backgroundColor: const Color(0xFF1A1A1A),
            title: const Text('Ta bort rapport'),
            content: const Text('Vill du ta bort rapporten permanent?'),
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
      await ApiService.deleteReport(widget.token, widget.reportId);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Rapporten togs bort.')));
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Kunde inte ta bort rapporten: $e')),
      );
    }
  }

  Future<void> _uploadImage(XFile file) async {
    final Uint8List bytes = await file.readAsBytes();
    await ApiService.uploadReportImage(
      widget.reportId,
      bytes,
      file.name,
      widget.token,
    );
  }

  Future<void> _pickFromGallery() async {
    final picked = await _imagePicker.pickMultiImage();
    if (picked.isEmpty) return;

    await _uploadImages(picked);
  }

  Future<void> _pickFromCamera() async {
    final picked = await _imagePicker.pickImage(source: ImageSource.camera);
    if (picked == null) return;

    await _uploadImages([picked]);
  }

  Future<void> _uploadImages(List<XFile> files) async {
    if (files.isEmpty) return;

    setState(() {
      _isUploading = true;
    });

    try {
      for (final file in files) {
        await _uploadImage(file);
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            files.length == 1
                ? 'Bild uppladdad till rapporten'
                : '${files.length} bilder uppladdade till rapporten',
          ),
        ),
      );

      await _refreshReport();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Kunde inte ladda upp bild: $e')));
    } finally {
      if (mounted) {
        setState(() {
          _isUploading = false;
        });
      }
    }
  }

  void _initializeWorkshopForm(ReportModel report) {
    if (_workshopFormInitialized && _formSourceUpdatedAt == report.updatedAt) {
      return;
    }

    _selectedStatus = report.status.isNotEmpty ? report.status : 'new';
    _selectedAssignedUserId = report.assignedToUserId > 0
        ? report.assignedToUserId
        : null;
    _fixDescriptionController.text = report.fixDescription;
    _formSourceUpdatedAt = report.updatedAt;
    _workshopFormInitialized = true;
  }

  void _resetWorkshopForm(ReportModel report) {
    _workshopFormInitialized = false;
    _initializeWorkshopForm(report);
  }

  Future<void> _saveWorkshopUpdate(ReportModel report) async {
    final fixDescription = _fixDescriptionController.text.trim();

    if (_selectedStatus == 'done' && fixDescription.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Skriv vad som gjordes innan rapporten markeras som klar.',
          ),
        ),
      );
      return;
    }

    setState(() {
      _isSavingStatus = true;
    });

    try {
      final updated = await ApiService.updateReportStatus(
        widget.reportId,
        widget.token,
        status: _selectedStatus,
        assignedToUserId: _selectedAssignedUserId,
        clearAssignment: _selectedAssignedUserId == null,
        fixDescription: fixDescription,
      );

      if (!mounted) return;

      _resetWorkshopForm(updated);

      setState(() {
        _reportFuture = Future<ReportModel>.value(updated);
      });

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Rapporten uppdaterades.')));
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Kunde inte uppdatera rapporten: $e')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSavingStatus = false;
        });
      }
    }
  }

  Future<void> _assignToMe(ReportModel report) async {
    final user = _currentUser;
    if (user == null) return;

    setState(() {
      _selectedAssignedUserId = user.id;
      if (_selectedStatus == 'new') {
        _selectedStatus = 'in_progress';
      }
    });

    await _saveWorkshopUpdate(report);
  }

  Color getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'new':
      case 'inskickad':
        return Colors.orange;
      case 'in_progress':
      case 'påbörjad':
        return Colors.blue;
      case 'waiting_parts':
        return Colors.deepPurpleAccent;
      case 'done':
      case 'klar':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  String getStatusLabel(String status) {
    switch (status.toLowerCase()) {
      case 'new':
        return 'Ny';
      case 'in_progress':
        return 'Påbörjad';
      case 'waiting_parts':
        return 'Väntar delar';
      case 'done':
        return 'Klar';
      default:
        return status;
    }
  }

  String formatDate(String value) {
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

  Widget buildInfoTile({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.shade900,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: const Color.fromARGB(255, 255, 106, 0)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(fontSize: 12, color: Colors.white70),
                ),
                const SizedBox(height: 4),
                Text(
                  value.isNotEmpty ? value : '-',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget buildSection({required String title, required Widget child}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        ),
        const SizedBox(height: 8),
        child,
      ],
    );
  }

  Widget buildImageGrid(ReportModel report) {
    final images = report.allImages;

    if (images.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.grey.shade900,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white10),
        ),
        child: const Text('Inga bilder uppladdade ännu.'),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = width >= 1120
            ? 3
            : width >= 700
            ? 2
            : 1;
        final rawTileWidth = columns == 1
            ? width
            : (width - ((columns - 1) * 12)) / columns;
        final tileWidth = rawTileWidth > 360 ? 360.0 : rawTileWidth;
        final imageCards = images.asMap().entries.map((entry) {
          final index = entry.key;
          final image = entry.value;
          return SizedBox(
            width: tileWidth,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        _ImagePreviewScreen(imageUrl: image.imageUrl),
                  ),
                );
              },
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.grey.shade900,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white10),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Stack(
                    children: [
                      AspectRatio(
                        aspectRatio: 4 / 3,
                        child: Image.network(
                          ApiService.imageUrl(image.imageUrl),
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) {
                            return Container(
                              color: Colors.grey.shade900,
                              alignment: Alignment.center,
                              child: const Padding(
                                padding: EdgeInsets.all(12),
                                child: Text(
                                  'Kunde inte ladda bilden',
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            );
                          },
                          loadingBuilder: (context, child, progress) {
                            if (progress == null) return child;
                            return Container(
                              color: Colors.grey.shade900,
                              alignment: Alignment.center,
                              child: const CircularProgressIndicator(),
                            );
                          },
                        ),
                      ),
                      Positioned(
                        right: 10,
                        bottom: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black87,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'Bild ${index + 1}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }).toList();

        return Wrap(spacing: 12, runSpacing: 12, children: imageCards);
      },
    );
  }

  List<AssignableUser> _resolvedAssignableUsers(ReportModel report) {
    final items = [..._assignableUsers];

    final currentUser = _currentUser;
    if (currentUser != null &&
        currentUser.canUpdateReportStatus &&
        !items.any((user) => user.id == currentUser.id)) {
      items.add(
        AssignableUser(
          id: currentUser.id,
          name: currentUser.name,
          email: currentUser.email,
          role: currentUser.role,
        ),
      );
    }

    if (report.assignedToUserId > 0 &&
        !items.any((user) => user.id == report.assignedToUserId)) {
      items.add(
        AssignableUser(
          id: report.assignedToUserId,
          name: report.assignedToName.isNotEmpty
              ? report.assignedToName
              : 'Nuvarande ansvarig',
          email: '',
          role: 'verkstad',
        ),
      );
    }

    items.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return items;
  }

  Widget buildWorkshopEditor(ReportModel report) {
    if (_isLoadingEditorContext) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.grey.shade900,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white10),
        ),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Laddar verkstadsåtgärder...',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            SizedBox(height: 10),
            LinearProgressIndicator(),
          ],
        ),
      );
    }

    final currentUser = _currentUser;
    if (currentUser == null || !currentUser.canUpdateReportStatus) {
      return const SizedBox.shrink();
    }

    final assignableUsers = _resolvedAssignableUsers(report);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.grey.shade900,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Verkstadsåtgärder',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 8),
          const Text(
            'Ändra status, välj ansvarig mekaniker och skriv vad som gjorts.',
            style: TextStyle(color: Colors.white70),
          ),
          if (_editorContextError != null) ...[
            const SizedBox(height: 12),
            Text(
              _editorContextError!,
              style: const TextStyle(color: Colors.orangeAccent),
            ),
          ],
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _selectedStatus,
            decoration: InputDecoration(
              labelText: 'Status',
              filled: true,
              fillColor: Colors.black26,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            items: const [
              DropdownMenuItem(value: 'new', child: Text('Ny')),
              DropdownMenuItem(value: 'in_progress', child: Text('Påbörjad')),
              DropdownMenuItem(
                value: 'waiting_parts',
                child: Text('Väntar delar'),
              ),
              DropdownMenuItem(value: 'done', child: Text('Klar')),
            ],
            onChanged: _isSavingStatus
                ? null
                : (value) {
                    if (value == null) return;
                    setState(() {
                      _selectedStatus = value;
                    });
                  },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int?>(
            initialValue: _selectedAssignedUserId,
            decoration: InputDecoration(
              labelText: 'Ansvarig mekaniker',
              filled: true,
              fillColor: Colors.black26,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            items: [
              const DropdownMenuItem<int?>(
                value: null,
                child: Text('Ej tilldelad'),
              ),
              ...assignableUsers.map(
                (user) => DropdownMenuItem<int?>(
                  value: user.id,
                  child: Text(user.label),
                ),
              ),
            ],
            onChanged: _isSavingStatus
                ? null
                : (value) {
                    setState(() {
                      _selectedAssignedUserId = value;
                    });
                  },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _fixDescriptionController,
            enabled: !_isSavingStatus,
            minLines: 4,
            maxLines: 6,
            decoration: InputDecoration(
              labelText: 'Åtgärd / vad som gjordes',
              hintText:
                  'Exempel: Bytt arbetsbelysning fram, kontrollerat säkring och testat funktion.',
              alignLabelWithHint: true,
              filled: true,
              fillColor: Colors.black26,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: _isSavingStatus ? null : () => _assignToMe(report),
                icon: const Icon(Icons.person_pin_circle_outlined),
                label: const Text('Tilldela mig'),
              ),
              OutlinedButton.icon(
                onPressed: _isSavingStatus
                    ? null
                    : () {
                        setState(() {
                          _selectedAssignedUserId = null;
                        });
                      },
                icon: const Icon(Icons.person_off_outlined),
                label: const Text('Rensa ansvarig'),
              ),
              OutlinedButton.icon(
                onPressed: _isSavingStatus
                    ? null
                    : () {
                        setState(() {
                          _selectedStatus = 'waiting_parts';
                        });
                      },
                icon: const Icon(Icons.inventory_2_outlined),
                label: const Text('Väntar delar'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (_isSavingStatus) ...[
            const LinearProgressIndicator(),
            const SizedBox(height: 10),
          ],
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _isSavingStatus
                  ? null
                  : () => _saveWorkshopUpdate(report),
              icon: const Icon(Icons.save_outlined),
              label: const Text('Spara verkstadsåtgärd'),
            ),
          ),
          if (_selectedStatus == 'done') ...[
            const SizedBox(height: 10),
            const Text(
              'När du markerar som klar bör åtgärdstexten beskriva vad som gjorts.',
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }

  Widget buildBody(ReportModel report, {String? warningText}) {
    _initializeWorkshopForm(report);

    return LayoutBuilder(
      builder: (context, constraints) {
        final contentWidth = constraints.maxWidth > 1180
            ? 1180.0
            : constraints.maxWidth;
        final infoColumns = contentWidth >= 1080
            ? 3
            : contentWidth >= 560
            ? 2
            : 1;
        final rawInfoWidth = infoColumns == 1
            ? contentWidth - 32
            : (contentWidth - 32 - ((infoColumns - 1) * 12)) / infoColumns;
        final infoWidth = rawInfoWidth > 360 ? 360.0 : rawInfoWidth;

        return RefreshIndicator(
          onRefresh: _refreshReport,
          child: Center(
            child: SizedBox(
              width: contentWidth,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(14),
                children: [
                  if (warningText != null) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.orange.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.orange.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Text(warningText),
                    ),
                  ],
                  Text(
                    report.category.isNotEmpty ? report.category : 'Felrapport',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: getStatusColor(
                            report.status,
                          ).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: getStatusColor(
                              report.status,
                            ).withValues(alpha: 0.3),
                          ),
                        ),
                        child: Text(
                          getStatusLabel(report.status),
                          style: TextStyle(
                            color: getStatusColor(report.status),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      if (report.vehicle.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade900,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            report.vehicle,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade900,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          report.imageCount == 1
                              ? '1 bild'
                              : '${report.imageCount} bilder',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      SizedBox(
                        width: infoWidth,
                        child: buildInfoTile(
                          icon: Icons.person_outline,
                          label: 'Rapporterad av',
                          value: report.reportedByName.isNotEmpty
                              ? '${report.reportedByName} (${report.reportedByRole})'
                              : '-',
                        ),
                      ),
                      SizedBox(
                        width: infoWidth,
                        child: buildInfoTile(
                          icon: Icons.build_circle_outlined,
                          label: 'Ansvarig',
                          value: report.assignedToName.isNotEmpty
                              ? report.assignedToName
                              : 'Ej tilldelad',
                        ),
                      ),
                      SizedBox(
                        width: infoWidth,
                        child: buildInfoTile(
                          icon: Icons.schedule,
                          label: 'Rapporterad',
                          value: formatDate(report.createdAt),
                        ),
                      ),
                      SizedBox(
                        width: infoWidth,
                        child: buildInfoTile(
                          icon: Icons.check_circle_outline,
                          label: 'Klar',
                          value: report.fixedAt.isNotEmpty
                              ? formatDate(report.fixedAt)
                              : 'Inte klar ännu',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  buildSection(
                    title: 'Beskrivning',
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade900,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white10),
                      ),
                      child: Text(
                        report.description.isNotEmpty
                            ? report.description
                            : 'Ingen beskrivning',
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  buildSection(
                    title: 'Åtgärd / vad som gjordes',
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: report.hasFixDescription
                            ? Colors.green.withValues(alpha: 0.08)
                            : Colors.grey.shade900,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: report.hasFixDescription
                              ? Colors.green.withValues(alpha: 0.22)
                              : Colors.white10,
                        ),
                      ),
                      child: Text(
                        report.hasFixDescription
                            ? report.fixDescription
                            : 'Ingen åtgärd registrerad ännu.',
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  buildWorkshopEditor(report),
                  if (_currentUser?.canUpdateReportStatus == true)
                    const SizedBox(height: 14),
                  LayoutBuilder(
                    builder: (context, buttonConstraints) {
                      final stackButtons = buttonConstraints.maxWidth < 760;
                      final actions = [
                        OutlinedButton.icon(
                          onPressed: _isUploading ? null : _pickFromGallery,
                          icon: const Icon(Icons.photo_library_outlined),
                          label: const Text('Lägg till'),
                        ),
                        OutlinedButton.icon(
                          onPressed: _isUploading ? null : _pickFromCamera,
                          icon: const Icon(Icons.photo_camera_outlined),
                          label: const Text('Ta bild'),
                        ),
                      ];

                      if (stackButtons) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Bilder',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(spacing: 8, runSpacing: 8, children: actions),
                          ],
                        );
                      }

                      return Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Bilder',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                          ),
                          actions.first,
                          const SizedBox(width: 8),
                          actions.last,
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 6),
                  if (_isUploading) ...[
                    const LinearProgressIndicator(),
                    const SizedBox(height: 10),
                  ],
                  buildImageGrid(report),
                  const SizedBox(height: 20),
                  buildSection(
                    title: 'Senast uppdaterad',
                    child: Text(formatDate(report.updatedAt)),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const BrandAppBarTitle(
          title: 'Rapportdetalj',
          subtitle: 'Fel, bilder och åtgärder',
        ),
        actions: [
          FutureBuilder<ReportModel>(
            future: _reportFuture,
            builder: (context, snapshot) {
              final report = snapshot.data ?? widget.initialReport;
              if (report == null || !_canEditReport(report)) {
                return const SizedBox.shrink();
              }
              return PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'edit') {
                    _showEditReportDialog(report);
                  } else if (value == 'delete' &&
                      (_currentUser?.canUpdateReportStatus ?? false)) {
                    _deleteReport();
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem<String>(
                    value: 'edit',
                    child: Text('Ändra rapport'),
                  ),
                  if (_currentUser?.canUpdateReportStatus ?? false)
                    const PopupMenuItem<String>(
                      value: 'delete',
                      child: Text('Ta bort rapport'),
                    ),
                ],
              );
            },
          ),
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
            onRefresh: (_) => _refreshReport(),
          ),
        ],
      ),
      body: SelectionArea(
        child: FutureBuilder<ReportModel>(
          future: _reportFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              if (widget.initialReport != null) {
                return buildBody(widget.initialReport!);
              }
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.hasError) {
              if (widget.initialReport != null) {
                return buildBody(
                  widget.initialReport!,
                  warningText:
                      'Kunde inte ladda full rapportdetalj just nu. Visar sparad sammanfattning tills vidare.',
                );
              }

              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.error_outline,
                        color: Colors.redAccent,
                        size: 48,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Kunde inte hämta rapportdetalj',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        snapshot.error.toString(),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton(
                        onPressed: _refreshReport,
                        child: const Text('Försök igen'),
                      ),
                    ],
                  ),
                ),
              );
            }

            final report = snapshot.data ?? widget.initialReport;
            if (report == null) {
              return const Center(child: Text('Rapporten kunde inte visas.'));
            }

            return buildBody(report);
          },
        ),
      ),
    );
  }
}

class _ImagePreviewScreen extends StatelessWidget {
  final String imageUrl;

  const _ImagePreviewScreen({required this.imageUrl});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: Center(
        child: InteractiveViewer(
          minScale: 0.7,
          maxScale: 4,
          child: Image.network(
            ApiService.imageUrl(imageUrl),
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) {
              return const Padding(
                padding: EdgeInsets.all(24),
                child: Text('Kunde inte ladda bilden'),
              );
            },
          ),
        ),
      ),
    );
  }
}
