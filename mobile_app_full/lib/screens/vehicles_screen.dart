import 'dart:async';

import 'package:flutter/material.dart';

import '../api_service.dart';
import '../models/app_user.dart';
import '../widgets/app_branding.dart';
import '../widgets/top_nav_actions.dart';
import 'dashboard_screen.dart';
import 'manage_vehicles_screen.dart';
import 'my_reports_screen.dart';
import 'notifications_screen.dart';
import 'profile_settings_screen.dart';
import 'quick_report_screen.dart';
import 'vehicle_detail_screen.dart';
import 'workshop_board_screen.dart';
import 'vehicle_history_screen.dart';

typedef VehiclesLoader =
    Future<List<dynamic>> Function(
      String token, {
      String? search,
      String? type,
      String? status,
      bool includeArchived,
      String? sortBy,
      bool descending,
    });
typedef VehiclesUserLoader = Future<AppUser> Function(String token);

class VehiclesScreen extends StatefulWidget {
  final String token;
  final AppUser? currentUser;
  final String? initialTypeFilter;
  final String? initialStatusFilter;
  final String? initialSort;
  final bool initialCompactView;
  final VehiclesLoader loadVehicles;
  final VehiclesUserLoader loadCurrentUser;

  const VehiclesScreen({
    super.key,
    required this.token,
    this.currentUser,
    this.initialTypeFilter,
    this.initialStatusFilter,
    this.initialSort,
    this.initialCompactView = false,
    this.loadVehicles = ApiService.getVehicles,
    this.loadCurrentUser = ApiService.getCurrentUser,
  });

  @override
  State<VehiclesScreen> createState() => _VehiclesScreenState();
}

class _VehiclesScreenState extends State<VehiclesScreen> {
  final TextEditingController _searchController = TextEditingController();

  List<dynamic> vehicles = [];
  bool isLoading = true;
  String error = '';
  AppUser? currentUser;
  String selectedType = 'alla';
  String selectedStatus = 'alla';
  String selectedSort = 'registration_number';
  bool sortDescending = false;
  bool includeArchived = false;
  bool compactView = false;
  bool _filtersExpanded = false;
  Timer? _searchDebounce;

  bool get canAccessWorkshopBoard =>
      currentUser?.canAccessWorkshopBoard ?? false;
  bool get canManageVehicles => currentUser?.canManageVehicles ?? false;
  bool get canViewVehicleHistory => currentUser?.canViewVehicleHistory ?? false;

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
    'alla': 'Alla',
    'lastbil': 'Lastbilar',
    'släp': 'Släp',
    'maskin': 'Maskiner',
    'lastväxlarflak': 'Flak',
    'personbil': 'Personbilar',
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
    currentUser = widget.currentUser;
    selectedType = widget.initialTypeFilter ?? selectedType;
    selectedStatus = widget.initialStatusFilter ?? selectedStatus;
    selectedSort = widget.initialSort ?? selectedSort;
    compactView = widget.initialCompactView;
    loadPage();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> loadPage() async {
    setState(() {
      isLoading = true;
      error = '';
    });

    try {
      final results = await Future.wait<dynamic>([
        widget.loadVehicles(
          widget.token,
          search: _searchController.text.trim(),
          type: selectedType,
          status: selectedStatus,
          includeArchived: includeArchived,
          sortBy: selectedSort,
          descending: sortDescending,
        ),
        currentUser == null
            ? widget.loadCurrentUser(widget.token)
            : Future<AppUser?>.value(currentUser),
      ]);

      if (!mounted) return;

      setState(() {
        vehicles = results[0] as List<dynamic>;
        final loadedUser = results[1];
        if (loadedUser is AppUser) {
          currentUser = loadedUser;
        }
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        error = 'Kunde inte hämta fordon: $e';
        isLoading = false;
      });
    }
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), loadPage);
  }

  Future<void> _openPage(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));

    if (!mounted) return;
    await loadPage();
  }

  Future<void> openMyReports() async {
    await _openPage(MyReportsScreen(token: widget.token));
  }

  Future<void> openNotifications() async {
    await _openPage(NotificationsScreen(token: widget.token));
  }

  Future<void> openProfileSettings() async {
    await _openPage(ProfileSettingsScreen(token: widget.token));
  }

  Future<void> _openGlobalHistory() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            VehicleHistoryScreen(token: widget.token, title: 'Alla fordon'),
      ),
    );
  }

  Future<void> openVehicleDetail(Map<String, dynamic> vehicle) async {
    await _openPage(VehicleDetailScreen(vehicle: vehicle, token: widget.token));
  }

  Future<void> openWorkshopBoard() async {
    await _openPage(WorkshopBoardScreen(token: widget.token));
  }

  Future<void> openManageVehicles() async {
    await _openPage(ManageVehiclesScreen(token: widget.token));
  }

  Future<void> openQuickReport() async {
    await _openPage(QuickReportScreen(token: widget.token));
  }

  String _vehicleTitle(Map<String, dynamic> vehicle) {
    final registrationNumber =
        vehicle['registration_number']?.toString().trim() ?? '';
    final regNumber = vehicle['reg_number']?.toString().trim() ?? '';
    final name = vehicle['name']?.toString().trim() ?? '';

    if (registrationNumber.isNotEmpty) return registrationNumber;
    if (regNumber.isNotEmpty) return regNumber;
    if (name.isNotEmpty) return name;

    return 'Fordon ${vehicle['id'] ?? ''}'.trim();
  }

  String _vehicleSubtitle(Map<String, dynamic> vehicle) {
    final brand = vehicle['brand']?.toString().trim() ?? '';
    final model = vehicle['model']?.toString().trim() ?? '';
    final type = vehicle['type']?.toString().trim() ?? '';
    final year = vehicle['year']?.toString().trim() ?? '';

    final parts = [
      brand,
      model,
      type,
      year,
    ].where((part) => part.isNotEmpty && part != '-').toList();

    return parts.isEmpty ? 'Tryck för att öppna fordon' : parts.join(' • ');
  }

  String _vehicleStatus(Map<String, dynamic> vehicle) {
    final status = vehicle['status']?.toString().trim() ?? '';
    return status.isEmpty ? 'ok' : status;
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

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'ok':
        return Colors.green;
      case 'fault':
        return accent;
      case 'service':
      case 'workshop':
        return Colors.blue;
      case 'do_not_use':
        return Colors.redAccent;
      default:
        return Colors.orange;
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
        return status.toUpperCase();
    }
  }

  String _typeLabel(String type) => _typeLabels[type] ?? type;

  Widget _buildChip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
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

  Widget _buildVehicleCard(Map<String, dynamic> vehicle) {
    final title = _vehicleTitle(vehicle);
    final subtitle = _vehicleSubtitle(vehicle);
    final status = _vehicleStatus(vehicle);
    final archived = _isArchived(vehicle);
    final statusColor = _statusColor(status);
    final openReportsCount = _readInt(vehicle, 'open_reports_count');
    final plannedServicesCount = _readInt(vehicle, 'planned_services_count');
    final overdueServicesCount = _readInt(vehicle, 'overdue_services_count');
    final isCompactMobile = MediaQuery.of(context).size.width < 1200;

    final chips = <Widget>[
      _buildChip(_statusLabel(status), statusColor),
      if (openReportsCount > 0) _buildChip('$openReportsCount fel', accent),
      if (plannedServicesCount > 0)
        _buildChip('$plannedServicesCount service', Colors.blue),
      if (overdueServicesCount > 0)
        _buildChip('$overdueServicesCount förfallen', Colors.redAccent),
      if (archived) _buildChip('Arkiverad', Colors.blueGrey),
    ];

    return Card(
      margin: EdgeInsets.only(bottom: isCompactMobile ? 4 : 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => openVehicleDetail(vehicle),
        child: Padding(
          padding: EdgeInsets.all(isCompactMobile ? 9 : 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: isCompactMobile ? 34 : 38,
                width: isCompactMobile ? 34 : 38,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  _iconForType(vehicle['type']?.toString() ?? ''),
                  color: accent,
                  size: isCompactMobile ? 18 : 20,
                ),
              ),
              SizedBox(width: isCompactMobile ? 12 : 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: isCompactMobile ? 14 : 15,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      maxLines: isCompactMobile ? 1 : 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white70,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(spacing: 6, runSpacing: 6, children: chips),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right, color: Colors.white54),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCompactTableHeader() {
    const headerStyle = TextStyle(
      color: Colors.white70,
      fontSize: 12,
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
          Expanded(flex: 18, child: Text('Regnr', style: headerStyle)),
          Expanded(flex: 28, child: Text('Fordon', style: headerStyle)),
          Expanded(flex: 16, child: Text('Status', style: headerStyle)),
          Expanded(
            flex: 10,
            child: Text('Fel', style: headerStyle, textAlign: TextAlign.center),
          ),
          Expanded(
            flex: 12,
            child: Text(
              'Service',
              style: headerStyle,
              textAlign: TextAlign.center,
            ),
          ),
          SizedBox(
            width: 118,
            child: Text(
              'Öppna',
              style: headerStyle,
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactTableRow(Map<String, dynamic> vehicle) {
    final title = _vehicleTitle(vehicle);
    final status = _vehicleStatus(vehicle);
    final archived = _isArchived(vehicle);
    final statusColor = _statusColor(status);
    final brand = vehicle['brand']?.toString().trim() ?? '';
    final model = vehicle['model']?.toString().trim() ?? '';
    final year = vehicle['year']?.toString().trim() ?? '';
    final secondary = [
      brand,
      model,
      if (year.isNotEmpty && year != '-') year,
    ].where((part) => part.isNotEmpty).join(' • ');

    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF171717),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            flex: 18,
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            flex: 28,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  secondary.isEmpty ? 'Ingen fordonsinfo' : secondary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70),
                ),
                if (archived)
                  const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: Text(
                      'Arkiverat fordon',
                      style: TextStyle(
                        color: Colors.blueGrey,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            flex: 16,
            child: Align(
              alignment: Alignment.centerLeft,
              child: _buildChip(_statusLabel(status), statusColor),
            ),
          ),
          Expanded(
            flex: 10,
            child: Text(
              '${_readInt(vehicle, 'open_reports_count')}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          Expanded(
            flex: 12,
            child: Text(
              '${_readInt(vehicle, 'planned_services_count')}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          SizedBox(
            width: 118,
            child: Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed: () => openVehicleDetail(vehicle),
                icon: const Icon(Icons.open_in_new, size: 15),
                label: const Text('Öppna'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTableView() {
    final items =
        vehicles.map((item) => Map<String, dynamic>.from(item as Map)).toList()
          ..sort((a, b) {
            final typeCompare = (_typeOrder[a['type']] ?? 99).compareTo(
              _typeOrder[b['type']] ?? 99,
            );
            if (typeCompare != 0) return typeCompare;
            return (a['registration_number']?.toString() ?? '').compareTo(
              b['registration_number']?.toString() ?? '',
            );
          });

    final groups = <String, List<Map<String, dynamic>>>{};
    for (final vehicle in items) {
      final type = vehicle['type']?.toString() ?? '';
      groups.putIfAbsent(type, () => <Map<String, dynamic>>[]).add(vehicle);
    }

    final orderedTypes = groups.keys.toList()
      ..sort((a, b) {
        final typeCompare = (_typeOrder[a] ?? 99).compareTo(
          _typeOrder[b] ?? 99,
        );
        if (typeCompare != 0) return typeCompare;
        return _typeLabel(a).compareTo(_typeLabel(b));
      });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: orderedTypes.map((type) {
        final rowsForType = groups[type] ?? const <Map<String, dynamic>>[];
        return Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildTypeSectionHeader(type, count: rowsForType.length),
              _buildCompactTableHeader(),
              ...rowsForType.map(_buildCompactTableRow),
            ],
          ),
        );
      }).toList(),
    );
  }

  IconData _iconForType(String type) {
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

  Widget _buildErrorState() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 80),
        const Icon(Icons.error_outline, size: 48, color: Colors.redAccent),
        const SizedBox(height: 16),
        const Center(
          child: Text(
            'Kunde inte hämta fordon',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: Text(
            error,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70),
          ),
        ),
        const SizedBox(height: 20),
        ElevatedButton(onPressed: loadPage, child: const Text('Försök igen')),
      ],
    );
  }

  Widget _buildEmptyState() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(24),
      children: [
        _buildFilterSection(),
        const SizedBox(height: 50),
        const Icon(
          Icons.local_shipping_outlined,
          size: 48,
          color: Colors.white54,
        ),
        const SizedBox(height: 16),
        const Center(
          child: Text(
            'Inga fordon matchar filtren',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ),
        const SizedBox(height: 8),
        const Center(
          child: Text(
            'Prova att söka på annat regnummer, byt typ eller visa arkiverade fordon.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70),
          ),
        ),
      ],
    );
  }

  Widget _buildTypeSectionHeader(String type, {int count = 0}) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 8),
      child: Row(
        children: [
          Icon(_iconForType(type), color: accent, size: 18),
          const SizedBox(width: 8),
          Text(
            _typeLabel(type),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          if (count > 0) ...[
            const SizedBox(width: 10),
            _buildChip('$count', Colors.white70),
          ],
        ],
      ),
    );
  }

  List<Widget> _buildGroupedVehicleCards() {
    final items =
        vehicles.map((item) => Map<String, dynamic>.from(item as Map)).toList()
          ..sort((a, b) {
            final typeCompare = (_typeOrder[a['type']] ?? 99).compareTo(
              _typeOrder[b['type']] ?? 99,
            );
            if (typeCompare != 0) return typeCompare;
            return (a['registration_number']?.toString() ?? '').compareTo(
              b['registration_number']?.toString() ?? '',
            );
          });

    final groups = <String, List<Map<String, dynamic>>>{};
    for (final vehicle in items) {
      final type = vehicle['type']?.toString() ?? '';
      groups.putIfAbsent(type, () => <Map<String, dynamic>>[]).add(vehicle);
    }

    final orderedTypes = groups.keys.toList()
      ..sort((a, b) {
        final typeCompare = (_typeOrder[a] ?? 99).compareTo(
          _typeOrder[b] ?? 99,
        );
        if (typeCompare != 0) return typeCompare;
        return _typeLabel(a).compareTo(_typeLabel(b));
      });

    final widgets = <Widget>[];
    for (final type in orderedTypes) {
      final sectionVehicles = groups[type] ?? const <Map<String, dynamic>>[];
      widgets.add(_buildTypeSectionHeader(type, count: sectionVehicles.length));
      widgets.addAll(sectionVehicles.map(_buildVehicleCard));
    }
    return widgets;
  }

  Widget _buildFilterSection() {
    final width = MediaQuery.of(context).size.width;
    final isCompactMobile = width < 900;
    final fieldWidth = isCompactMobile ? double.infinity : 210.0;

    Widget dropdownControl({
      Key? fieldKey,
      required String label,
      required String value,
      required Map<String, String> options,
      required ValueChanged<String> onChanged,
      double? width,
    }) {
      final field = DropdownButtonFormField<String>(
        key: fieldKey,
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(labelText: label, isDense: true),
        items: options.entries
            .map(
              (entry) =>
                  DropdownMenuItem(value: entry.key, child: Text(entry.value)),
            )
            .toList(),
        onChanged: (next) {
          if (next == null) return;
          onChanged(next);
        },
      );
      if (width == null || width == double.infinity) return field;
      return SizedBox(width: width, child: field);
    }

    Widget searchRow() => Row(
      children: [
        Expanded(
          child: TextField(
            key: const ValueKey('vehicles.search'),
            controller: _searchController,
            onChanged: _onSearchChanged,
            decoration: InputDecoration(
              hintText: 'Sök fordon',
              isDense: true,
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchController.text.isEmpty
                  ? null
                  : IconButton(
                      onPressed: () {
                        _searchController.clear();
                        loadPage();
                      },
                      icon: const Icon(Icons.clear),
                    ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        IconButton(
          tooltip: compactView ? 'Visa kortvy' : 'Visa kompakt lista',
          onPressed: () => setState(() => compactView = !compactView),
          icon: Icon(
            compactView
                ? Icons.view_agenda_outlined
                : Icons.table_rows_outlined,
          ),
        ),
      ],
    );

    Widget actionWrap() => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        FilterChip(
          key: const ValueKey('vehicles.filter.sort_direction'),
          visualDensity: VisualDensity.compact,
          label: Text(sortDescending ? 'Fallande' : 'Stigande'),
          selected: sortDescending,
          onSelected: (value) {
            setState(() => sortDescending = value);
            loadPage();
          },
        ),
        if (canManageVehicles)
          FilterChip(
            key: const ValueKey('vehicles.filter.include_archived'),
            visualDensity: VisualDensity.compact,
            label: const Text('Visa arkiverade också'),
            selected: includeArchived,
            onSelected: (value) {
              setState(() => includeArchived = value);
              loadPage();
            },
          ),
        OutlinedButton.icon(
          key: const ValueKey('vehicles.filter.clear'),
          onPressed: () {
            _searchController.clear();
            setState(() {
              selectedType = 'alla';
              selectedStatus = 'alla';
              selectedSort = 'registration_number';
              sortDescending = false;
              includeArchived = false;
            });
            loadPage();
          },
          icon: const Icon(Icons.filter_alt_off_outlined),
          label: const Text('Rensa filter'),
        ),
        if (canViewVehicleHistory)
          OutlinedButton.icon(
            onPressed: _openGlobalHistory,
            icon: const Icon(Icons.history_outlined),
            label: const Text('Historik'),
          ),
        if (canManageVehicles)
          OutlinedButton.icon(
            onPressed: openManageVehicles,
            icon: const Icon(Icons.edit_road_outlined),
            label: const Text('Hantera fordon'),
          ),
      ],
    );

    Widget compactFilters() => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 10),
        dropdownControl(
          fieldKey: const ValueKey('vehicles.filter.type'),
          label: 'Typ',
          value: selectedType,
          options: _typeLabels,
          onChanged: (value) {
            setState(() => selectedType = value);
            loadPage();
          },
        ),
        const SizedBox(height: 10),
        dropdownControl(
          fieldKey: const ValueKey('vehicles.filter.status'),
          label: 'Status',
          value: selectedStatus,
          options: _statusLabels,
          onChanged: (value) {
            setState(() => selectedStatus = value);
            loadPage();
          },
        ),
        const SizedBox(height: 10),
        dropdownControl(
          fieldKey: const ValueKey('vehicles.filter.sort'),
          label: 'Sortera efter',
          value: selectedSort,
          options: _sortLabels,
          onChanged: (value) {
            setState(() => selectedSort = value);
            loadPage();
          },
        ),
        const SizedBox(height: 10),
        actionWrap(),
      ],
    );

    Widget desktopFilters() => Column(
      children: [
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            dropdownControl(
              fieldKey: const ValueKey('vehicles.filter.type'),
              label: 'Typ',
              value: selectedType,
              options: _typeLabels,
              width: fieldWidth,
              onChanged: (value) {
                setState(() => selectedType = value);
                loadPage();
              },
            ),
            dropdownControl(
              fieldKey: const ValueKey('vehicles.filter.status'),
              label: 'Status',
              value: selectedStatus,
              options: _statusLabels,
              width: fieldWidth,
              onChanged: (value) {
                setState(() => selectedStatus = value);
                loadPage();
              },
            ),
            dropdownControl(
              fieldKey: const ValueKey('vehicles.filter.sort'),
              label: 'Sortera efter',
              value: selectedSort,
              options: _sortLabels,
              width: fieldWidth,
              onChanged: (value) {
                setState(() => selectedSort = value);
                loadPage();
              },
            ),
            actionWrap(),
          ],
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
          searchRow(),
          if (isCompactMobile) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const ValueKey('vehicles.filter.toggle'),
              onPressed: () =>
                  setState(() => _filtersExpanded = !_filtersExpanded),
              icon: Icon(
                _filtersExpanded ? Icons.expand_less : Icons.expand_more,
              ),
              label: Text(_filtersExpanded ? 'Dölj filter' : 'Visa filter'),
            ),
            if (_filtersExpanded) compactFilters(),
          ] else
            desktopFilters(),
        ],
      ),
    );
  }

  Widget _buildQuickOverview() {
    int countWhere(String status) => vehicles.where((item) {
      final map = Map<String, dynamic>.from(item as Map);
      return (map['status']?.toString() ?? '') == status && !_isArchived(map);
    }).length;
    final archivedCount = vehicles
        .where((item) => _isArchived(Map<String, dynamic>.from(item as Map)))
        .length;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _buildChip('${vehicles.length} träffar', Colors.white70),
        _buildChip('${countWhere('fault')} med fel', Colors.orange),
        _buildChip('${countWhere('workshop')} i verkstad', Colors.blue),
        _buildChip('${countWhere('ok')} OK', Colors.green),
        if (includeArchived)
          _buildChip('$archivedCount arkiverade', Colors.blueGrey),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E0E0E),
      appBar: AppBar(
        title: const BrandAppBarTitle(
          title: 'Fordon',
          subtitle: 'Sök, filtrera och öppna',
        ),
        actions: [
          AppTopMenuActions(
            token: widget.token,
            currentUser: currentUser,
            onOpenHome: (user) async {
              if (user == null) return;
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      DashboardScreen(token: widget.token, currentUser: user),
                ),
              );
            },
            onOpenNotifications: (_) => openNotifications(),
            onOpenMyReports: (_) => openMyReports(),
            onOpenQuickReport: (_) => openQuickReport(),
            onOpenWorkshopBoard: canAccessWorkshopBoard
                ? (_) => openWorkshopBoard()
                : null,
            onOpenManageVehicles: canManageVehicles
                ? (_) => openManageVehicles()
                : null,
            onOpenProfileSettings: (_) => openProfileSettings(),
            onRefresh: (_) => loadPage(),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: loadPage,
        child: isLoading
            ? const Center(child: CircularProgressIndicator())
            : error.isNotEmpty
            ? _buildErrorState()
            : vehicles.isEmpty
            ? _buildEmptyState()
            : LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 1000;
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
                    children: [
                      _buildFilterSection(),
                      const SizedBox(height: 10),
                      _buildQuickOverview(),
                      const SizedBox(height: 12),
                      if (wide && compactView)
                        _buildTableView()
                      else
                        ..._buildGroupedVehicleCards(),
                    ],
                  );
                },
              ),
      ),
    );
  }
}
