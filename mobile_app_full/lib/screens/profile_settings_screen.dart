import 'package:flutter/material.dart';

import '../api_service.dart';
import '../widgets/app_branding.dart';
import '../widgets/top_nav_actions.dart';
import '../main.dart';
import '../models/app_user.dart';
import 'manage_users_screen.dart';
import 'quick_report_screen.dart';
import 'my_reports_screen.dart';
import 'dashboard_screen.dart';
import 'manage_vehicles_screen.dart';
import 'notifications_screen.dart';
import 'workshop_board_screen.dart';

class ProfileSettingsScreen extends StatefulWidget {
  final String token;

  const ProfileSettingsScreen({super.key, required this.token});

  @override
  State<ProfileSettingsScreen> createState() => _ProfileSettingsScreenState();
}

class _ProfileSettingsScreenState extends State<ProfileSettingsScreen> {
  static const brandOrange = Color.fromARGB(255, 255, 106, 0);
  late Future<AppUser> _userFuture;

  @override
  void initState() {
    super.initState();
    _userFuture = ApiService.getCurrentUser(widget.token);
  }

  Future<void> _refresh() async {
    final future = ApiService.getCurrentUser(widget.token);
    if (!mounted) return;
    setState(() {
      _userFuture = future;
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

  Future<void> _logout() async {
    await ApiService.clearSavedToken();
    if (!mounted) return;

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  Widget _actionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: brandOrange.withValues(alpha: 0.14),
          child: Icon(icon, color: brandOrange),
        ),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const BrandAppBarTitle(title: 'Profil & inställningar', subtitle: 'Konto och inloggning'),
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
            onOpenProfileSettings: (_) async {},
            onRefresh: (_) => _refresh(),
          ),
        ],
      ),
      body: FutureBuilder<AppUser>(
        future: _userFuture,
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
                    const Text('Kunde inte hämta profil'),
                    const SizedBox(height: 8),
                    Text('${snapshot.error}', textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    ElevatedButton(onPressed: _refresh, child: const Text('Försök igen')),
                  ],
                ),
              ),
            );
          }

          final user = snapshot.data;
          if (user == null) {
            return const Center(child: Text('Ingen användare hittades.'));
          }

          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF1A1A1A), Color(0xFF101010)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 32,
                        backgroundColor: brandOrange.withValues(alpha: 0.18),
                        child: Text(
                          user.name.isNotEmpty ? user.name[0].toUpperCase() : '?',
                          style: const TextStyle(
                            color: brandOrange,
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user.name,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(user.email, style: const TextStyle(color: Colors.white70)),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: brandOrange.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(color: brandOrange.withValues(alpha: 0.35)),
                                  ),
                                  child: Text(
                                    _formatRole(user.role),
                                    style: const TextStyle(color: brandOrange, fontWeight: FontWeight.bold),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: Colors.white10,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(user.companyName),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                _actionTile(
                  icon: Icons.notifications_none,
                  title: 'Notiser',
                  subtitle: 'Se alla uppdateringar och tilldelningar',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => NotificationsScreen(token: widget.token),
                    ),
                  ),
                ),
                if (user.canAccessWorkshopBoard)
                  _actionTile(
                    icon: Icons.view_kanban_outlined,
                    title: 'Verkstadstavla',
                    subtitle: 'Alla aktiva ärenden och statusflöde',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => WorkshopBoardScreen(token: widget.token),
                      ),
                    ),
                  ),
                if (user.canManageUsers)
                  _actionTile(
                    icon: Icons.people_outline,
                    title: 'Användare',
                    subtitle: 'Skapa och överblicka användare',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ManageUsersScreen(token: widget.token),
                      ),
                    ),
                  ),
                if (user.canManageVehicles)
                  _actionTile(
                    icon: Icons.local_shipping_outlined,
                    title: 'Fordon',
                    subtitle: 'Lägg till och överblicka fordon',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ManageVehiclesScreen(token: widget.token),
                      ),
                    ),
                  ),
                Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: Colors.redAccent.withValues(alpha: 0.14),
                      child: const Icon(Icons.logout, color: Colors.redAccent),
                    ),
                    title: const Text('Logga ut'),
                    subtitle: const Text('Rensa sparad inloggning på enheten'),
                    onTap: _logout,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
