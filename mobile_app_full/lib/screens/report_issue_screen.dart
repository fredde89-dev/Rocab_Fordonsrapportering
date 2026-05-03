import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../api_service.dart';
import '../widgets/app_branding.dart';
import 'workshop_board_screen.dart';
import 'manage_vehicles_screen.dart';
import 'quick_report_screen.dart';
import 'profile_settings_screen.dart';
import 'notifications_screen.dart';
import 'my_reports_screen.dart';
import 'dashboard_screen.dart';
import '../widgets/top_nav_actions.dart';

class ReportIssueScreen extends StatefulWidget {
  final int vehicleId;
  final String token;
  final String registrationNumber;

  const ReportIssueScreen({
    super.key,
    required this.vehicleId,
    required this.token,
    required this.registrationNumber,
  });

  @override
  State<ReportIssueScreen> createState() => _ReportIssueScreenState();
}

class _ReportIssueScreenState extends State<ReportIssueScreen> {
  final descriptionController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  String selectedCategory = 'bromsar';
  String message = '';
  bool isLoading = false;
  final List<XFile> selectedImages = [];

  Future<void> pickImages() async {
    final picked = await _picker.pickMultiImage();
    if (picked.isEmpty) return;

    if (!mounted) return;
    setState(() {
      selectedImages.addAll(picked);
    });
  }

  Future<void> takePhoto() async {
    final picked = await _picker.pickImage(source: ImageSource.camera);
    if (picked == null) return;

    if (!mounted) return;
    setState(() {
      selectedImages.add(picked);
    });
  }

  void removeImageAt(int index) {
    setState(() {
      selectedImages.removeAt(index);
    });
  }

  Future<void> submitIssue() async {
    if (descriptionController.text.trim().isEmpty) {
      setState(() {
        message = 'Skriv en beskrivning av felet';
      });
      return;
    }

    setState(() {
      isLoading = true;
      message = '';
    });

    try {
      final report = await ApiService.reportIssue(
        widget.vehicleId,
        selectedCategory,
        descriptionController.text.trim(),
        widget.token,
      );

      final reportId = report['id'] as int;

      for (final image in selectedImages) {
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
            selectedImages.isNotEmpty
                ? 'Felrapport och ${selectedImages.length} bild(er) uppladdade'
                : 'Felrapport skapad',
          ),
        ),
      );

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        message = 'Fel vid rapportering: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: BrandAppBarTitle(title: 'Rapportera fel', subtitle: widget.registrationNumber),
        actions: [
          AppTopMenuActions(
            token: widget.token,
            onOpenHome: (user) async {
              if (user == null) return;
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (_) => DashboardScreen(token: widget.token, currentUser: user)),
                (route) => false,
              );
            },
            onOpenNotifications: (_) async => Navigator.push(context, MaterialPageRoute(builder: (_) => NotificationsScreen(token: widget.token))),
            onOpenMyReports: (_) async => Navigator.push(context, MaterialPageRoute(builder: (_) => MyReportsScreen(token: widget.token))),
            onOpenQuickReport: (_) async => Navigator.push(context, MaterialPageRoute(builder: (_) => QuickReportScreen(token: widget.token))),
            onOpenWorkshopBoard: (_) async => Navigator.push(context, MaterialPageRoute(builder: (_) => WorkshopBoardScreen(token: widget.token))),
            onOpenManageVehicles: (_) async => Navigator.push(context, MaterialPageRoute(builder: (_) => ManageVehiclesScreen(token: widget.token))),
            onOpenProfileSettings: (_) async => Navigator.push(context, MaterialPageRoute(builder: (_) => ProfileSettingsScreen(token: widget.token))),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: ListView(
          children: [
            DropdownButtonFormField<String>(
              initialValue: selectedCategory,
              decoration: const InputDecoration(
                labelText: 'Kategori',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 'motor', child: Text('Motor')),
                DropdownMenuItem(value: 'bromsar', child: Text('Bromsar')),
                DropdownMenuItem(value: 'däck', child: Text('Däck')),
                DropdownMenuItem(value: 'belysning', child: Text('Belysning')),
                DropdownMenuItem(value: 'hydraulik', child: Text('Hydraulik')),
                DropdownMenuItem(value: 'kaross', child: Text('Kaross')),
                DropdownMenuItem(value: 'elektriskt', child: Text('Elektriskt')),
                DropdownMenuItem(value: 'övrigt', child: Text('Övrigt')),
              ],
              onChanged: (value) {
                if (value == null) return;
                setState(() {
                  selectedCategory = value;
                });
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: descriptionController,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Beskrivning',
                border: OutlineInputBorder(),
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: pickImages,
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Välj bilder'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: takePhoto,
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const Text('Ta bild'),
                  ),
                ),
              ],
            ),
            if (selectedImages.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text(
                'Valda bilder',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              ...List.generate(selectedImages.length, (index) {
                final image = selectedImages[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: const Icon(Icons.image_outlined),
                    title: Text(image.name),
                    trailing: IconButton(
                      onPressed: () => removeImageAt(index),
                      icon: const Icon(Icons.close),
                    ),
                  ),
                );
              }),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: isLoading ? null : submitIssue,
                child: isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Skicka rapport'),
              ),
            ),
            if (message.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text(
                message,
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
