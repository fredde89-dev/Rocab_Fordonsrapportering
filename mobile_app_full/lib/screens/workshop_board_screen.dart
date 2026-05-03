// ignore_for_file: control_flow_in_finally

import 'package:flutter/material.dart';

import '../api_service.dart';
import '../models/app_user.dart';
import '../models/report_model.dart';
import '../utils/vehicle_type_utils.dart';
import '../widgets/app_branding.dart';
import '../widgets/top_nav_actions.dart';
import 'dashboard_screen.dart';
import 'manage_vehicles_screen.dart';
import 'my_reports_screen.dart';
import 'notifications_screen.dart';
import 'profile_settings_screen.dart';
import 'quick_report_screen.dart';
import 'report_detail_screen.dart';

class WorkshopBoardScreen extends StatefulWidget {
  final String token;

  const WorkshopBoardScreen({super.key, required this.token});

  @override
  State<WorkshopBoardScreen> createState() => _WorkshopBoardScreenState();
}

class _WorkshopBoardScreenState extends State<WorkshopBoardScreen>
    with SingleTickerProviderStateMixin {
  static const brandOrange = Color.fromARGB(255, 255, 106, 0);
  static const bgColor = Color(0xFF0E0E0E);
  static const cardColor = Color(0xFF1A1A1A);
  static const borderColor = Color(0xFF2D2D2D);

  late TabController _tabController;
  late Future<List<ReportModel>> reportsFuture;

  final searchController = TextEditingController();
  final Set<int> _updatingReportIds = <int>{};

  AppUser? _currentUser;
  String searchText = '';
  String selectedType = 'alla';

  final List<_BoardTab> tabs = const [
    _BoardTab(keyName: 'all', label: 'Alla', statuses: []),
    _BoardTab(keyName: 'new', label: 'Nya', statuses: ['new', 'inskickad']),
    _BoardTab(
      keyName: 'progress',
      label: 'Pågående',
      statuses: ['påbörjad', 'in_progress', 'waiting_parts', 'workshop'],
    ),
    _BoardTab(keyName: 'done', label: 'Klara', statuses: ['done', 'klar']),
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: tabs.length, vsync: this);
    reportsFuture = ApiService.getWorkshopReports(widget.token);
    _loadCurrentUser();
  }

  @override
  void dispose() {
    _tabController.dispose();
    searchController.dispose();
    super.dispose();
  }

  Future<void> _loadCurrentUser() async {
    try {
      final user = await ApiService.getCurrentUser(widget.token);
      if (!mounted) return;
      setState(() {
        _currentUser = user;
      });
    } catch (_) {}
  }

  Future<void> refreshReports() async {
    final future = ApiService.getWorkshopReports(widget.token);
    if (!mounted) return;
    setState(() {
      reportsFuture = future;
    });
    await future;
  }

  Future<void> _openReportDetail(ReportModel report) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReportDetailScreen(
          token: widget.token,
          reportId: report.id,
          initialReport: report,
        ),
      ),
    );

    if (!mounted) return;
    await refreshReports();
  }

  Future<void> _quickUpdateStatus(
    ReportModel report, {
    required String status,
    bool assignToMe = false,
  }) async {
    if (_updatingReportIds.contains(report.id)) return;

    if (status == 'done' && !report.hasFixDescription) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Öppna rapporten och skriv åtgärdstext innan du markerar den som klar.',
          ),
        ),
      );
      await _openReportDetail(report);
      return;
    }

    setState(() {
      _updatingReportIds.add(report.id);
    });

    try {
      await ApiService.updateReportStatus(
        report.id,
        widget.token,
        status: status,
        assignedToUserId: assignToMe
            ? _currentUser?.id
            : report.assignedToUserId,
        clearAssignment: false,
        fixDescription: report.fixDescription,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Rapport ${report.id} uppdaterad till ${getStatusLabel(status).toLowerCase()}.',
          ),
        ),
      );

      await refreshReports();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Kunde inte uppdatera rapporten: $e')),
      );
    } finally {
      if (!mounted) return;
      setState(() {
        _updatingReportIds.remove(report.id);
      });
    }
  }

  Color getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'new':
      case 'inskickad':
        return Colors.orange;
      case 'påbörjad':
      case 'in_progress':
        return Colors.blue;
      case 'waiting_parts':
      case 'workshop':
        return Colors.deepPurpleAccent;
      case 'done':
      case 'klar':
        return Colors.green;
      case 'do_not_use':
      case 'kör ej':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  String getStatusLabel(String status) {
    switch (status.toLowerCase()) {
      case 'new':
      case 'inskickad':
        return 'Ny';
      case 'påbörjad':
      case 'in_progress':
        return 'Påbörjad';
      case 'waiting_parts':
      case 'workshop':
        return 'Väntar delar';
      case 'done':
      case 'klar':
        return 'Klar';
      case 'do_not_use':
      case 'kör ej':
        return 'Kör ej';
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

  DateTime _reportDate(ReportModel report) {
    try {
      return DateTime.parse(report.createdAt).toLocal();
    } catch (_) {
      return DateTime.fromMillisecondsSinceEpoch(0);
    }
  }

  int _compareNewestFirst(ReportModel a, ReportModel b) {
    return _reportDate(b).compareTo(_reportDate(a));
  }

  bool _isCompletedStatus(String status) {
    final normalized = status.toLowerCase();
    return normalized == 'done' ||
        normalized == 'klar' ||
        normalized == 'completed';
  }

  List<ReportModel> filterReports(List<ReportModel> reports, _BoardTab tab) {
    final query = searchText.trim().toLowerCase();

    final filtered = reports.where((report) {
      final status = report.status.toLowerCase();
      final reportType = normalizeVehicleType(report.vehicleType);

      final statusMatch = tab.keyName == 'all'
          ? !_isCompletedStatus(status)
          : tab.statuses.contains(status);
      final typeMatch = selectedType == 'alla' || reportType == selectedType;
      final searchMatch =
          query.isEmpty ||
          report.category.toLowerCase().contains(query) ||
          report.description.toLowerCase().contains(query) ||
          report.vehicle.toLowerCase().contains(query) ||
          report.registrationNumber.toLowerCase().contains(query) ||
          report.status.toLowerCase().contains(query) ||
          report.assignedToName.toLowerCase().contains(query) ||
          vehicleTypeLabel(
            reportType,
            plural: true,
          ).toLowerCase().contains(query);

      return statusMatch && typeMatch && searchMatch;
    }).toList();

    filtered.sort(_compareNewestFirst);
    return filtered;
  }

  Widget buildStatusChip(String status) {
    final color = getStatusColor(status);
    final label = getStatusLabel(status);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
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
          fontSize: 11,
        ),
      ),
    );
  }

  Widget _buildMetaPill({
    required IconData icon,
    required String text,
    Color? iconColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: iconColor ?? Colors.white70),
          const SizedBox(width: 6),
          Text(
            text,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildActionButtons(ReportModel report, {bool compact = false}) {
    final isBusy = _updatingReportIds.contains(report.id);
    final currentRoleCanAct = _currentUser?.canUpdateReportStatus ?? false;
    final status = report.status.toLowerCase();
    final buttons = <Widget>[];

    void addCompactButton({
      required String label,
      required VoidCallback? onPressed,
      bool filled = false,
    }) {
      final child = filled
          ? ElevatedButton(
              onPressed: onPressed,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                visualDensity: VisualDensity.compact,
              ),
              child: Text(label),
            )
          : OutlinedButton(
              onPressed: onPressed,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                visualDensity: VisualDensity.compact,
              ),
              child: Text(label),
            );
      buttons.add(compact ? SizedBox(width: 108, child: child) : child);
    }

    if (status == 'new') {
      addCompactButton(
        label: 'Ta ärende',
        onPressed: isBusy || !currentRoleCanAct
            ? null
            : () => _quickUpdateStatus(
                report,
                status: 'in_progress',
                assignToMe: true,
              ),
        filled: true,
      );
    }

    if (status == 'in_progress') {
      addCompactButton(
        label: 'Väntar delar',
        onPressed: isBusy || !currentRoleCanAct
            ? null
            : () => _quickUpdateStatus(
                report,
                status: 'waiting_parts',
                assignToMe: report.assignedToUserId <= 0,
              ),
      );
    }

    if (status == 'waiting_parts') {
      addCompactButton(
        label: 'Återuppta',
        onPressed: isBusy || !currentRoleCanAct
            ? null
            : () => _quickUpdateStatus(
                report,
                status: 'in_progress',
                assignToMe: report.assignedToUserId <= 0,
              ),
      );
    }

    addCompactButton(
      label: status == 'done' ? 'Öppna' : 'Detaljer',
      onPressed: isBusy ? null : () => _openReportDetail(report),
    );

    return buttons;
  }

  Widget buildEmpty(String text) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 90),
        Icon(
          Icons.assignment_outlined,
          size: 52,
          color: Colors.white.withValues(alpha: 0.55),
        ),
        const SizedBox(height: 16),
        Center(
          child: Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }

  Widget buildError(Object error) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 90),
        const Icon(Icons.error_outline, size: 52, color: Colors.redAccent),
        const SizedBox(height: 16),
        const Center(
          child: Text(
            'Kunde inte hämta verkstadstavlan',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: Text(
            error.toString(),
            style: const TextStyle(color: Colors.white70),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 20),
        ElevatedButton(
          onPressed: () {
            setState(() {
              reportsFuture = ApiService.getWorkshopReports(widget.token);
            });
          },
          child: const Text('Försök igen'),
        ),
      ],
    );
  }

  Widget _buildTypeSectionHeader(String type, int count) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 4, 2, 6),
      child: Row(
        children: [
          Container(
            height: 30,
            width: 30,
            decoration: BoxDecoration(
              color: brandOrange.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(vehicleTypeIcon(type), color: brandOrange, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  vehicleTypeLabel(type, plural: true),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  count == 1 ? '1 rapport' : '$count rapporter',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
          Text(
            'Nyast först',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.55),
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopTableHeader() {
    const headerStyle = TextStyle(
      color: Colors.white70,
      fontSize: 11,
      fontWeight: FontWeight.w700,
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Row(
        children: [
          SizedBox(width: 150, child: Text('Inkommet', style: headerStyle)),
          SizedBox(width: 190, child: Text('Fordon', style: headerStyle)),
          SizedBox(width: 150, child: Text('Kategori', style: headerStyle)),
          SizedBox(width: 120, child: Text('Status', style: headerStyle)),
          SizedBox(width: 160, child: Text('Ansvarig', style: headerStyle)),
          Expanded(child: Text('Beskrivning', style: headerStyle)),
          SizedBox(width: 230, child: Text('Åtgärd', style: headerStyle)),
        ],
      ),
    );
  }

  Widget _buildDesktopListRow(ReportModel report) {
    final isBusy = _updatingReportIds.contains(report.id);
    final reportType = normalizeVehicleType(report.vehicleType);
    final vehicleText = report.registrationNumber.isNotEmpty
        ? '${report.registrationNumber} ${report.brand} ${report.model}'.trim()
        : report.vehicle;

    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 150,
                child: Text(
                  formatDate(report.createdAt),
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ),
              SizedBox(
                width: 190,
                child: Row(
                  children: [
                    Icon(
                      vehicleTypeIcon(reportType),
                      size: 18,
                      color: brandOrange,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        vehicleText.isEmpty ? 'Okänt fordon' : vehicleText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 150,
                child: Text(
                  report.category.isEmpty ? '-' : report.category,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
              SizedBox(width: 120, child: buildStatusChip(report.status)),
              SizedBox(
                width: 160,
                child: Text(
                  report.assignedToName.isEmpty
                      ? 'Ej tilldelad'
                      : report.assignedToName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: report.assignedToName.isEmpty
                        ? Colors.white54
                        : Colors.white,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  report.description.isEmpty
                      ? 'Ingen beskrivning'
                      : report.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 230,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.end,
                  children: _buildActionButtons(report),
                ),
              ),
            ],
          ),
          if (isBusy) ...[
            const SizedBox(height: 10),
            const LinearProgressIndicator(),
          ],
        ],
      ),
    );
  }

  Widget _buildMobileListCard(ReportModel report) {
    final isBusy = _updatingReportIds.contains(report.id);
    final reportType = normalizeVehicleType(report.vehicleType);
    final vehicleText = report.registrationNumber.isNotEmpty
        ? '${report.registrationNumber} ${report.brand} ${report.model}'.trim()
        : report.vehicle;

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _openReportDetail(report),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 30,
                    width: 30,
                    decoration: BoxDecoration(
                      color: brandOrange.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(
                      vehicleTypeIcon(reportType),
                      color: brandOrange,
                      size: 15,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          report.category.isEmpty
                              ? 'Okänd kategori'
                              : report.category,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          vehicleText.isEmpty ? 'Okänt fordon' : vehicleText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  buildStatusChip(report.status),
                ],
              ),
              const SizedBox(height: 7),
              Text(
                report.description.isEmpty
                    ? 'Ingen beskrivning'
                    : report.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 7),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _buildMetaPill(
                    icon: Icons.schedule,
                    text: formatDate(report.createdAt),
                  ),
                  _buildMetaPill(
                    icon: Icons.local_shipping_outlined,
                    text: vehicleTypeLabel(reportType),
                    iconColor: brandOrange,
                  ),
                  if (report.assignedToName.isNotEmpty)
                    _buildMetaPill(
                      icon: Icons.person_outline,
                      text: report.assignedToName,
                      iconColor: brandOrange,
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _buildActionButtons(report, compact: true),
              ),
              if (isBusy) ...[
                const SizedBox(height: 8),
                const LinearProgressIndicator(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTypeSection(String type, List<ReportModel> reports) {
    final sortedReports = [...reports]..sort(_compareNewestFirst);
    final isCompactMobile = MediaQuery.of(context).size.width < 1100;

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildTypeSectionHeader(type, sortedReports.length),
          if (isCompactMobile)
            ...sortedReports.map(_buildMobileListCard)
          else ...[
            _buildDesktopTableHeader(),
            ...sortedReports.map(_buildDesktopListRow),
          ],
        ],
      ),
    );
  }

  List<Widget> _buildGroupedSections(List<ReportModel> reports) {
    final groups = <String, List<ReportModel>>{};
    for (final report in reports) {
      final type = normalizeVehicleType(report.vehicleType).isEmpty
          ? 'okänd'
          : normalizeVehicleType(report.vehicleType);
      groups.putIfAbsent(type, () => <ReportModel>[]).add(report);
    }

    final orderedTypes = sortVehicleTypes(
      groups.keys.where((type) => type != 'okänd'),
    );
    if (groups.containsKey('okänd')) {
      orderedTypes.add('okänd');
    }

    return orderedTypes
        .map(
          (type) =>
              _buildTypeSection(type, groups[type] ?? const <ReportModel>[]),
        )
        .toList();
  }

  Widget _buildTypeFilterChips() {
    final options = <String, String>{'alla': 'Alla typer'};
    for (final entry in vehicleTypePluralLabels.entries) {
      if (entry.key == 'alla') continue;
      options[entry.key] = entry.value;
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.entries.map((entry) {
        final selected = entry.key == selectedType;
        return ChoiceChip(
          label: Text(entry.value),
          selected: selected,
          onSelected: (_) {
            setState(() {
              selectedType = entry.key;
            });
          },
          selectedColor: brandOrange.withValues(alpha: 0.22),
          side: BorderSide(
            color: selected
                ? brandOrange.withValues(alpha: 0.45)
                : Colors.white12,
          ),
          labelStyle: TextStyle(
            color: selected ? brandOrange : Colors.white,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
          backgroundColor: Colors.white.withValues(alpha: 0.04),
        );
      }).toList(),
    );
  }

  Widget buildTabContent(List<ReportModel> allReports, _BoardTab tab) {
    final filtered = filterReports(allReports, tab);

    if (filtered.isEmpty) {
      final filterLabel = selectedType == 'alla'
          ? 'Inga rapporter i "${tab.label}"'
          : 'Inga ${vehicleTypeLabel(selectedType, plural: true).toLowerCase()} i "${tab.label}"';
      return RefreshIndicator(
        onRefresh: refreshReports,
        child: buildEmpty(filterLabel),
      );
    }

    return RefreshIndicator(
      onRefresh: refreshReports,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        children: _buildGroupedSections(filtered),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: const Color(0xFF121212),
        foregroundColor: Colors.white,
        elevation: 0,
        title: const BrandAppBarTitle(
          title: 'Verkstadstavla',
          subtitle: 'Aktiva ärenden och status',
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
            onOpenWorkshopBoard: (_) async {},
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
            onRefresh: (_) => refreshReports(),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          indicatorColor: brandOrange,
          labelColor: brandOrange,
          unselectedLabelColor: Colors.white70,
          tabs: tabs.map((tab) => Tab(text: tab.label)).toList(),
        ),
      ),
      body: Column(
        children: [
          Container(
            color: const Color(0xFF121212),
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: searchController,
                  onChanged: (value) {
                    setState(() {
                      searchText = value;
                    });
                  },
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText:
                        'Sök på fordon, kategori, status eller ansvarig...',
                    hintStyle: const TextStyle(color: Colors.white54),
                    prefixIcon: const Icon(Icons.search, color: Colors.white70),
                    filled: true,
                    fillColor: cardColor,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: borderColor),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: borderColor),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: brandOrange),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.sort,
                      size: 16,
                      color: Colors.white.withValues(alpha: 0.72),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Sortering: nyast inkommet först',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.78),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'Fordonstyp',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.82),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                _buildTypeFilterChips(),
                if (_currentUser != null) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(
                        Icons.person_outline,
                        color: Colors.white.withValues(alpha: 0.8),
                        size: 16,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Inloggad: ${_currentUser!.name} (${_currentUser!.role})',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<List<ReportModel>>(
              future: reportsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(color: brandOrange),
                  );
                }

                if (snapshot.hasError) {
                  return RefreshIndicator(
                    onRefresh: refreshReports,
                    child: buildError(snapshot.error!),
                  );
                }

                final reports = snapshot.data ?? [];

                return TabBarView(
                  controller: _tabController,
                  children: tabs
                      .map((tab) => buildTabContent(reports, tab))
                      .toList(),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _BoardTab {
  final String keyName;
  final String label;
  final List<String> statuses;

  const _BoardTab({
    required this.keyName,
    required this.label,
    required this.statuses,
  });
}
