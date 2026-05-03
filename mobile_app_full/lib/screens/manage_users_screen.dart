// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';

import '../api_service.dart';
import '../models/user_summary_model.dart';
import '../widgets/app_branding.dart';
import 'workshop_board_screen.dart';
import 'manage_vehicles_screen.dart';
import 'quick_report_screen.dart';
import 'profile_settings_screen.dart';
import 'notifications_screen.dart';
import 'my_reports_screen.dart';
import 'dashboard_screen.dart';
import '../widgets/top_nav_actions.dart';

class ManageUsersScreen extends StatefulWidget {
  final String token;

  const ManageUsersScreen({super.key, required this.token});

  @override
  State<ManageUsersScreen> createState() => _ManageUsersScreenState();
}

class _ManageUsersScreenState extends State<ManageUsersScreen> {
  late Future<List<UserSummaryModel>> _usersFuture;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _usersFuture = ApiService.getUsers(widget.token);
  }

  Future<void> _refresh() async {
    final future = ApiService.getUsers(widget.token);
    if (!mounted) return;
    setState(() {
      _usersFuture = future;
    });
    await future;
  }

  String _formatRole(String role) {
    switch (role) {
      case 'arbetsledare':
        return 'Arbetsledare';
      case 'verkstad':
        return 'Verkstad';
      case 'chaufför':
        return 'Chaufför';
      default:
        return role;
    }
  }

  Future<void> _pickAndImportUsers() async {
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

      final response = await ApiService.importUsersSpreadsheet(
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
          title: const Text('Användarimport klar'),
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
                  const Text(
                    'För nya användare måste kolumnerna namn, e-post, roll och lösenord finnas.',
                  ),
                  const SizedBox(height: 8),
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
        SnackBar(content: Text('Kunde inte importera användare: $e')),
      );
    }
  }

  Future<void> _showUserDialog({UserSummaryModel? user}) async {
    final isEdit = user != null;
    final nameController = TextEditingController(text: user?.name ?? '');
    final emailController = TextEditingController(text: user?.email ?? '');
    final passwordController = TextEditingController();
    String selectedRole = user?.role ?? 'chaufför';
    String error = '';
    bool isSaving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            Future<void> save() async {
              if (nameController.text.trim().isEmpty ||
                  emailController.text.trim().isEmpty) {
                setModalState(() => error = 'Fyll i namn och e-post.');
                return;
              }
              if (!isEdit && passwordController.text.trim().isEmpty) {
                setModalState(
                  () => error = 'Skriv ett lösenord för den nya användaren.',
                );
                return;
              }

              setModalState(() {
                isSaving = true;
                error = '';
              });

              try {
                if (isEdit) {
                  await ApiService.updateUser(
                    widget.token,
                    user.id,
                    name: nameController.text.trim(),
                    email: emailController.text.trim(),
                    role: selectedRole,
                    password: passwordController.text.trim().isEmpty
                        ? null
                        : passwordController.text.trim(),
                  );
                } else {
                  await ApiService.createUser(
                    widget.token,
                    name: nameController.text.trim(),
                    email: emailController.text.trim(),
                    password: passwordController.text.trim(),
                    role: selectedRole,
                  );
                }

                if (!mounted) return;
                Navigator.pop(dialogContext);
                ScaffoldMessenger.of(this.context).showSnackBar(
                  SnackBar(
                    content: Text(
                      isEdit
                          ? 'Användaren uppdaterades.'
                          : 'Användaren skapades.',
                    ),
                  ),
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
              backgroundColor: const Color(0xFF171717),
              title: Text(isEdit ? 'Ändra användare' : 'Ny användare'),
              content: SizedBox(
                width: 520,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: nameController,
                        decoration: const InputDecoration(labelText: 'Namn'),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: emailController,
                        decoration: const InputDecoration(labelText: 'E-post'),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: selectedRole,
                        decoration: const InputDecoration(labelText: 'Roll'),
                        items: const [
                          DropdownMenuItem(
                            value: 'chaufför',
                            child: Text('Chaufför'),
                          ),
                          DropdownMenuItem(
                            value: 'verkstad',
                            child: Text('Verkstad'),
                          ),
                          DropdownMenuItem(
                            value: 'arbetsledare',
                            child: Text('Arbetsledare'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value == null) return;
                          setModalState(() => selectedRole = value);
                        },
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: passwordController,
                        decoration: InputDecoration(
                          labelText: isEdit
                              ? 'Nytt lösenord (valfritt)'
                              : 'Lösenord',
                        ),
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
                      : const Text('Spara'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _confirmDelete(UserSummaryModel user) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF171717),
        title: const Text('Ta bort användare'),
        content: Text(
          'Vill du ta bort ${user.name}? Om användaren har rapporter, historik eller andra kopplingar kommer borttagningen att stoppas av säkerhetsskäl.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Avbryt'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Ta bort'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await ApiService.deleteUser(widget.token, user.id);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('${user.name} togs bort.')));
      await _refresh();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  List<UserSummaryModel> _applySearch(List<UserSummaryModel> users) {
    final query = _search.trim().toLowerCase();
    if (query.isEmpty) return users;
    return users.where((user) {
      return user.name.toLowerCase().contains(query) ||
          user.email.toLowerCase().contains(query) ||
          _formatRole(user.role).toLowerCase().contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const BrandAppBarTitle(
          title: 'Användare',
          subtitle: 'Skapa, ändra och ta bort',
        ),
        actions: [
          IconButton(
            onPressed: _pickAndImportUsers,
            icon: const Icon(Icons.upload_file_outlined),
            tooltip: 'Importera Excel',
          ),
          IconButton(
            onPressed: () => _showUserDialog(),
            icon: const Icon(Icons.person_add_alt_1),
            tooltip: 'Skapa användare',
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
      body: FutureBuilder<List<UserSummaryModel>>(
        future: _usersFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Kunde inte hämta användare'),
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

          final users = _applySearch(snapshot.data ?? const []);
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                const BrandHeroCard(
                  title: 'Håll ordning på användarna',
                  subtitle:
                      'Arbetsledaren kan skapa nya användare, ändra roller och rensa bort konton som inte längre ska finnas kvar i systemet.',
                ),
                const SizedBox(height: 14),
                TextField(
                  onChanged: (value) => setState(() => _search = value),
                  decoration: const InputDecoration(
                    labelText: 'Sök användare',
                    hintText: 'Namn, e-post eller roll',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
                const SizedBox(height: 14),
                if (users.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(18),
                      child: Text('Inga användare matchar sökningen.'),
                    ),
                  )
                else
                  ...users.map(
                    (user) => Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: const Color.fromARGB(
                            255,
                            255,
                            106,
                            0,
                          ).withValues(alpha: 0.16),
                          child: Text(
                            user.name.isNotEmpty
                                ? user.name[0].toUpperCase()
                                : '?',
                            style: const TextStyle(
                              color: Color.fromARGB(255, 255, 106, 0),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        title: Text(user.name),
                        subtitle: Text(
                          '${user.email}\n${_formatRole(user.role)}',
                        ),
                        isThreeLine: true,
                        trailing: PopupMenuButton<String>(
                          onSelected: (value) {
                            if (value == 'edit') {
                              _showUserDialog(user: user);
                            } else if (value == 'delete') {
                              _confirmDelete(user);
                            }
                          },
                          itemBuilder: (context) => const [
                            PopupMenuItem(
                              value: 'edit',
                              child: Text('Ändra användare'),
                            ),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text('Ta bort användare'),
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
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showUserDialog(),
        backgroundColor: const Color.fromARGB(255, 255, 106, 0),
        foregroundColor: Colors.black,
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Ny användare'),
      ),
    );
  }
}
