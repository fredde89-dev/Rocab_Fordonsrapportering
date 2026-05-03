import 'package:flutter/material.dart';

import '../api_service.dart';
import '../main.dart';
import '../models/app_user.dart';
import '../utils/vehicle_type_utils.dart';
import '../widgets/app_branding.dart';
import '../widgets/top_nav_actions.dart';
import 'manage_users_screen.dart';
import 'manage_vehicles_screen.dart';
import 'my_reports_screen.dart';
import 'notifications_screen.dart';
import 'profile_settings_screen.dart';
import 'quick_report_screen.dart';
import 'vehicles_screen.dart';
import 'workshop_board_screen.dart';

typedef DashboardVehicleLoader = Future<List<dynamic>> Function(String token);
typedef DashboardUserLoader = Future<AppUser> Function(String token);
typedef DashboardReportsLoader = Future<List<dynamic>> Function(String token);
typedef DashboardNotificationsLoader =
    Future<List<dynamic>> Function(String token);
typedef DashboardVehiclesScreenBuilder =
    Widget Function({
      required String token,
      required AppUser currentUser,
      String? initialStatusFilter,
      String? initialTypeFilter,
      String? initialSort,
      required bool initialCompactView,
    });

Widget _defaultDashboardVehiclesScreenBuilder({
  required String token,
  required AppUser currentUser,
  String? initialStatusFilter,
  String? initialTypeFilter,
  String? initialSort,
  required bool initialCompactView,
}) {
  return VehiclesScreen(
    token: token,
    currentUser: currentUser,
    initialStatusFilter: initialStatusFilter,
    initialTypeFilter: initialTypeFilter,
    initialSort: initialSort,
    initialCompactView: initialCompactView,
  );
}

class DashboardScreen extends StatefulWidget {
  final String token;
  final AppUser currentUser;
  final DashboardVehicleLoader loadVehicles;
  final DashboardUserLoader loadCurrentUser;
  final DashboardReportsLoader loadWorkshopReports;
  final DashboardReportsLoader loadMyReports;
  final DashboardNotificationsLoader loadNotifications;
  final DashboardVehiclesScreenBuilder buildVehiclesScreen;

  const DashboardScreen({
    super.key,
    required this.token,
    required this.currentUser,
    this.loadVehicles = ApiService.getVehicles,
    this.loadCurrentUser = ApiService.getCurrentUser,
    this.loadWorkshopReports = ApiService.getWorkshopReports,
    this.loadMyReports = ApiService.getMyReports,
    this.loadNotifications = ApiService.getNotifications,
    this.buildVehiclesScreen = _defaultDashboardVehiclesScreenBuilder,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late AppUser currentUser;
  bool isLoading = true;
  String error = '';
  List<Map<String, dynamic>> vehicles = const [];
  int openReportsCount = 0;
  int unreadNotificationsCount = 0;

  bool get _isDriverOnly =>
      !currentUser.canAccessWorkshopBoard &&
      !currentUser.canManageUsers &&
      !currentUser.canManageVehicles;

  @override
  void initState() {
    super.initState();
    currentUser = widget.currentUser;
    _loadDashboard();
  }

  Future<void> _loadDashboard() async {
    setState(() {
      isLoading = true;
      error = '';
    });

    try {
      final futures = <Future<dynamic>>[
        widget.loadVehicles(widget.token),
        widget.loadCurrentUser(widget.token),
        currentUser.canAccessWorkshopBoard
            ? widget.loadWorkshopReports(widget.token)
            : widget.loadMyReports(widget.token),
        widget.loadNotifications(widget.token),
      ];

      final results = await Future.wait<dynamic>(futures);
      if (!mounted) return;

      final vehiclesData = (results[0] as List<dynamic>)
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
      final reportsData = results[2] as List<dynamic>;
      final notificationsData = results[3] as List<dynamic>;

      setState(() {
        vehicles = vehiclesData;
        currentUser = results[1] as AppUser;
        openReportsCount = reportsData.length;
        unreadNotificationsCount = notificationsData
            .where((item) => item.readStatus == false)
            .length;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        error = 'Kunde inte ladda startsidan: $e';
        isLoading = false;
      });
    }
  }

  Future<void> _openPage(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));

    if (!mounted) return;
    await _loadDashboard();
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

  int _countByStatus(String status) {
    return vehicles
        .where((vehicle) => (vehicle['status']?.toString() ?? '') == status)
        .length;
  }

  int _countWithOpenReports() {
    return vehicles
        .where((vehicle) => _readInt(vehicle, 'open_reports_count') > 0)
        .length;
  }

  int _countPlannedServices() {
    return vehicles.fold<int>(
      0,
      (sum, vehicle) => sum + _readInt(vehicle, 'planned_services_count'),
    );
  }

  int _countByType(String type) {
    final normalizedType = normalizeVehicleType(type);
    return vehicles
        .where(
          (vehicle) => normalizeVehicleType(vehicle['type']) == normalizedType,
        )
        .length;
  }

  List<String> _availableTypes() {
    return sortVehicleTypes(
      vehicles
          .map((vehicle) => vehicle['type'])
          .where((type) => normalizeVehicleType(type).isNotEmpty)
          .map((type) => type.toString()),
    );
  }

  int _readInt(Map<String, dynamic> vehicle, String key) {
    final value = vehicle[key];
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  Future<void> _openVehicleList({
    String? status,
    String? type,
    String? sort,
    bool compact = true,
  }) async {
    await _openPage(
      widget.buildVehiclesScreen(
        token: widget.token,
        currentUser: currentUser,
        initialStatusFilter: status,
        initialTypeFilter: type,
        initialSort: sort,
        initialCompactView: compact,
      ),
    );
  }

  Widget _buildStatCard({
    required String title,
    required String value,
    required IconData icon,
    required VoidCallback onTap,
    Color iconColor = const Color.fromARGB(255, 255, 106, 0),
  }) {
    final compact = MediaQuery.of(context).size.width < 720;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 12 : 14,
          vertical: compact ? 10 : 12,
        ),
        decoration: BoxDecoration(
          color: const Color(0xFF171717),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white10),
        ),
        child: Row(
          children: [
            Container(
              height: compact ? 34 : 38,
              width: compact ? 34 : 38,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: iconColor, size: compact ? 18 : 20),
            ),
            SizedBox(width: compact ? 9 : 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: compact ? 12 : 13,
                      height: 1,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: compact ? 18 : 22,
                      height: 1,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right,
              color: Colors.white30,
              size: compact ? 18 : 20,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickAction({
    Key? actionKey,
    required String title,
    required IconData icon,
    required VoidCallback onTap,
    String? subtitle,
    Color color = const Color.fromARGB(255, 255, 106, 0),
    bool primary = false,
  }) {
    final isCompactMobile = MediaQuery.of(context).size.width < 1000;
    return InkWell(
      key: actionKey,
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: isCompactMobile ? 11 : 13,
          vertical: isCompactMobile ? 8 : 10,
        ),
        decoration: BoxDecoration(
          color: primary
              ? const Color.fromARGB(255, 255, 106, 0)
              : const Color(0xFF171717),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: primary ? Colors.transparent : Colors.white10,
          ),
          boxShadow: primary
              ? const [
                  BoxShadow(
                    color: Color(0x22000000),
                    blurRadius: 12,
                    offset: Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Row(
          children: [
            Container(
              width: isCompactMobile ? 32 : 36,
              height: isCompactMobile ? 32 : 36,
              decoration: BoxDecoration(
                color: primary
                    ? Colors.black.withValues(alpha: 0.12)
                    : color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                color: primary ? Colors.black : color,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: isCompactMobile ? 13 : 15,
                      fontWeight: FontWeight.w800,
                      color: primary ? Colors.black : Colors.white,
                    ),
                  ),
                  if (subtitle != null && subtitle.trim().isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: isCompactMobile ? 10 : 11,
                        height: 1.2,
                        color: primary
                            ? Colors.black.withValues(alpha: 0.72)
                            : Colors.white60,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Icon(
              Icons.chevron_right,
              color: primary
                  ? Colors.black.withValues(alpha: 0.7)
                  : Colors.white24,
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildQuickActions() {
    final items = <Widget>[
      _buildQuickAction(
        actionKey: const ValueKey('dashboard.quick_action.report_issue'),
        title: 'Rapportera fel',
        subtitle: 'Välj fordon och skicka felrapport direkt.',
        icon: Icons.report_problem_outlined,
        primary: true,
        onTap: () => _openPage(QuickReportScreen(token: widget.token)),
      ),
      _buildQuickAction(
        actionKey: const ValueKey('dashboard.quick_action.vehicles'),
        title: 'Fordon',
        subtitle: 'Sök och öppna fordon.',
        icon: Icons.local_shipping_outlined,
        onTap: () => _openVehicleList(compact: true),
      ),
      _buildQuickAction(
        title: 'Mina rapporter',
        subtitle: 'Följ dina egna ärenden.',
        icon: Icons.assignment_outlined,
        color: Colors.orangeAccent,
        onTap: () => _openPage(MyReportsScreen(token: widget.token)),
      ),
      _buildQuickAction(
        title: 'Notiser',
        subtitle: 'Se uppdateringar från systemet.',
        icon: Icons.notifications_active_outlined,
        color: Colors.amber,
        onTap: () => _openPage(NotificationsScreen(token: widget.token)),
      ),
    ];

    if (currentUser.canAccessWorkshopBoard) {
      items.add(
        _buildQuickAction(
          title: 'Verkstadstavla',
          subtitle: 'Öppna verkstadens kö.',
          icon: Icons.view_kanban_outlined,
          color: Colors.lightBlueAccent,
          onTap: () => _openPage(WorkshopBoardScreen(token: widget.token)),
        ),
      );
    }

    if (currentUser.canManageVehicles) {
      items.add(
        _buildQuickAction(
          title: 'Hantera fordon',
          subtitle: 'Lägg till, redigera och arkivera.',
          icon: Icons.add_road_outlined,
          color: Colors.deepOrangeAccent,
          onTap: () => _openPage(ManageVehiclesScreen(token: widget.token)),
        ),
      );
    }

    if (currentUser.canManageUsers) {
      items.add(
        _buildQuickAction(
          title: 'Hantera användare',
          subtitle: 'Skapa och ändra användare.',
          icon: Icons.groups_outlined,
          color: Colors.greenAccent,
          onTap: () => _openPage(ManageUsersScreen(token: widget.token)),
        ),
      );
    }

    items.add(
      _buildQuickAction(
        title: 'Profil & inställningar',
        subtitle: 'Se konto och logga ut.',
        icon: Icons.person_outline,
        color: Colors.white,
        onTap: () => _openPage(ProfileSettingsScreen(token: widget.token)),
      ),
    );

    return items;
  }

  Widget _statusBadge({
    Key? badgeKey,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      key: badgeKey,
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Text(
          label,
          style: TextStyle(color: color, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  List<Widget> _buildOverviewStats() {
    if (_isDriverOnly) {
      return <Widget>[
        _buildStatCard(
          title: 'Fordon totalt',
          value: '${vehicles.length}',
          icon: Icons.local_shipping_outlined,
          onTap: () => _openVehicleList(compact: true),
        ),
        _buildStatCard(
          title: 'Mina öppna rapporter',
          value: '$openReportsCount',
          icon: Icons.assignment_late_outlined,
          iconColor: Colors.deepOrangeAccent,
          onTap: () => _openPage(MyReportsScreen(token: widget.token)),
        ),
        _buildStatCard(
          title: 'Olästa notiser',
          value: '$unreadNotificationsCount',
          icon: Icons.notifications_none,
          iconColor: Colors.amber,
          onTap: () => _openPage(NotificationsScreen(token: widget.token)),
        ),
      ];
    }

    return <Widget>[
      _buildStatCard(
        title: 'Fordon totalt',
        value: '${vehicles.length}',
        icon: Icons.local_shipping_outlined,
        onTap: () => _openVehicleList(compact: true),
      ),
      _buildStatCard(
        title: 'Med öppna fel',
        value: '${_countWithOpenReports()}',
        icon: Icons.warning_amber_rounded,
        iconColor: Colors.orange,
        onTap: () => _openVehicleList(status: 'fault', compact: true),
      ),
      _buildStatCard(
        title: 'Öppna rapporter',
        value: '$openReportsCount',
        icon: Icons.assignment_late_outlined,
        iconColor: Colors.deepOrangeAccent,
        onTap: () => _openPage(
          currentUser.canAccessWorkshopBoard
              ? WorkshopBoardScreen(token: widget.token)
              : MyReportsScreen(token: widget.token),
        ),
      ),
      _buildStatCard(
        title: 'Planerad service',
        value: '${_countPlannedServices()}',
        icon: Icons.build_circle_outlined,
        iconColor: Colors.blue,
        onTap: () => _openVehicleList(sort: 'planned_services', compact: true),
      ),
      _buildStatCard(
        title: 'Olästa notiser',
        value: '$unreadNotificationsCount',
        icon: Icons.notifications_none,
        iconColor: Colors.amber,
        onTap: () => _openPage(NotificationsScreen(token: widget.token)),
      ),
    ];
  }

  Widget _buildSummaryStrip() {
    final summaryText = _isDriverOnly
        ? 'Här ser du dina viktigaste lägen direkt.'
        : 'Snabb överblick över fordon, fel och verkstadsläget.';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF171717),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white10),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stacked = constraints.maxWidth < 960;
          final badges = Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _statusBadge(
                badgeKey: const ValueKey('dashboard.status.ok'),
                label: 'OK ${_countByStatus('ok')}',
                color: Colors.green,
                onTap: () => _openVehicleList(status: 'ok', compact: true),
              ),
              _statusBadge(
                badgeKey: const ValueKey('dashboard.status.fault'),
                label: 'Fel ${_countByStatus('fault')}',
                color: Colors.orange,
                onTap: () => _openVehicleList(status: 'fault', compact: true),
              ),
              _statusBadge(
                badgeKey: const ValueKey('dashboard.status.workshop'),
                label: 'Verkstad ${_countByStatus('workshop')}',
                color: Colors.blue,
                onTap: () =>
                    _openVehicleList(status: 'workshop', compact: true),
              ),
              _statusBadge(
                badgeKey: const ValueKey('dashboard.status.do_not_use'),
                label: 'Kör ej ${_countByStatus('do_not_use')}',
                color: Colors.redAccent,
                onTap: () =>
                    _openVehicleList(status: 'do_not_use', compact: true),
              ),
            ],
          );

          if (stacked) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Hej ${currentUser.name}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  summaryText,
                  style: const TextStyle(
                    color: Colors.white70,
                    height: 1.2,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 10),
                badges,
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Hej ${currentUser.name}',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      summaryText,
                      style: const TextStyle(
                        color: Colors.white70,
                        height: 1.2,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Flexible(child: badges),
            ],
          );
        },
      ),
    );
  }

  Widget _buildTypeJumpSection() {
    final types = _availableTypes();
    if (types.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF171717),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Fordonstyper',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          const Text(
            'Öppna rätt fordonsgrupp direkt.',
            style: TextStyle(color: Colors.white70),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: types.map((type) {
              final count = _countByType(type);
              return InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () => _openVehicleList(type: type, compact: true),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        vehicleTypeIcon(type),
                        color: const Color.fromARGB(255, 255, 106, 0),
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${vehicleTypeLabel(type, plural: true)} ($count)',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isCompactMobile = MediaQuery.of(context).size.width < 1000;
    final quickActions = isCompactMobile
        ? _buildQuickActions().take(2).toList()
        : _buildQuickActions();
    final stats = _buildOverviewStats();

    return Scaffold(
      appBar: AppBar(
        title: const BrandAppBarTitle(
          title: 'Startsida',
          subtitle: 'Fordonsrapportering • ROCAB',
        ),
        actions: [
          AppTopMenuActions(
            token: widget.token,
            currentUser: currentUser,
            onOpenNotifications: (_) =>
                _openPage(NotificationsScreen(token: widget.token)),
            onOpenMyReports: (_) =>
                _openPage(MyReportsScreen(token: widget.token)),
            onOpenQuickReport: (_) =>
                _openPage(QuickReportScreen(token: widget.token)),
            onOpenWorkshopBoard: (_) =>
                _openPage(WorkshopBoardScreen(token: widget.token)),
            onOpenManageVehicles: (_) =>
                _openPage(ManageVehiclesScreen(token: widget.token)),
            onOpenProfileSettings: (_) =>
                _openPage(ProfileSettingsScreen(token: widget.token)),
            onRefresh: (_) => _loadDashboard(),
            onLogout: (_) => _logout(),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadDashboard,
        child: isLoading
            ? const Center(child: CircularProgressIndicator())
            : error.isNotEmpty
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(20),
                children: [
                  const SizedBox(height: 80),
                  const Center(child: Text('Kunde inte ladda startsidan')),
                  const SizedBox(height: 8),
                  Text(error, textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _loadDashboard,
                    child: const Text('Försök igen'),
                  ),
                ],
              )
            : LayoutBuilder(
                builder: (context, constraints) {
                  final quickCrossAxisCount = constraints.maxWidth >= 1500
                      ? 4
                      : constraints.maxWidth >= 980
                      ? 3
                      : constraints.maxWidth >= 640
                      ? 2
                      : 1;
                  final statCrossAxisCount = constraints.maxWidth >= 1700
                      ? 5
                      : constraints.maxWidth >= 1320
                      ? 4
                      : constraints.maxWidth >= 900
                      ? 3
                      : constraints.maxWidth >= 560
                      ? 2
                      : 1;
                  final quickChildAspectRatio = constraints.maxWidth >= 1500
                      ? 4.4
                      : constraints.maxWidth >= 1100
                      ? 4.0
                      : constraints.maxWidth >= 720
                      ? 3.6
                      : 4.2;
                  final statChildAspectRatio = constraints.maxWidth >= 1700
                      ? 5.8
                      : constraints.maxWidth >= 1400
                      ? 5.2
                      : constraints.maxWidth >= 980
                      ? 4.4
                      : constraints.maxWidth >= 640
                      ? 3.9
                      : 4.4;

                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
                    children: [
                      _buildSummaryStrip(),
                      const SizedBox(height: 8),
                      if (quickActions.isNotEmpty) ...[
                        const Text(
                          'Snabbknappar',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: quickActions.length,
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: quickCrossAxisCount,
                                childAspectRatio: quickChildAspectRatio,
                                crossAxisSpacing: 10,
                                mainAxisSpacing: 10,
                              ),
                          itemBuilder: (context, index) => quickActions[index],
                        ),
                        const SizedBox(height: 12),
                      ],
                      _buildTypeJumpSection(),
                      const SizedBox(height: 12),
                      const Text(
                        'Översikt',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: stats.length,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: statCrossAxisCount,
                          childAspectRatio: statChildAspectRatio,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                        ),
                        itemBuilder: (context, index) => stats[index],
                      ),
                    ],
                  );
                },
              ),
      ),
    );
  }
}
