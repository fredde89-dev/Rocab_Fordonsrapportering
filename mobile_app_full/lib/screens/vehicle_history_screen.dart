import 'dart:async';

import 'package:flutter/material.dart';

import '../api_service.dart';
import '../widgets/app_branding.dart';
import '../widgets/top_nav_actions.dart';
import '../models/app_user.dart';
import '../models/history_entry_model.dart';
import 'workshop_board_screen.dart';
import 'manage_vehicles_screen.dart';
import 'quick_report_screen.dart';
import 'profile_settings_screen.dart';
import 'notifications_screen.dart';
import 'my_reports_screen.dart';
import 'dashboard_screen.dart';

class VehicleHistoryScreen extends StatefulWidget {
  final int? vehicleId;
  final String token;
  final String title;

  const VehicleHistoryScreen({
    super.key,
    this.vehicleId,
    required this.token,
    required this.title,
  });

  @override
  State<VehicleHistoryScreen> createState() => _VehicleHistoryScreenState();
}

class _VehicleHistoryScreenState extends State<VehicleHistoryScreen> {
  late Future<List<HistoryEntryModel>> _historyFuture;
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;
  AppUser? _currentUser;

  bool get _isGlobalView => widget.vehicleId == null;

  @override
  void initState() {
    super.initState();
    _historyFuture = _loadHistory();
    _loadCurrentUser();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadCurrentUser() async {
    try {
      final user = await ApiService.getCurrentUser(widget.token);
      if (!mounted) return;
      setState(() => _currentUser = user);
    } catch (_) {}
  }

  Future<List<HistoryEntryModel>> _loadHistory() {
    final search = _searchController.text.trim();
    if (_isGlobalView) {
      return ApiService.getCompanyHistory(
        widget.token,
        search: search.isEmpty ? null : search,
      );
    }

    return ApiService.getVehicleHistory(
      widget.vehicleId!,
      widget.token,
      search: search.isEmpty ? null : search,
    );
  }

  Future<void> _refresh() async {
    final future = _loadHistory();
    if (!mounted) return;
    setState(() {
      _historyFuture = future;
    });
    await future;
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), _refresh);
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

  Color _eventColor(HistoryEntryModel item) {
    if (item.eventType.contains('done')) return Colors.green;
    if (item.eventType.contains('cancel')) return Colors.redAccent;
    if (item.eventType.contains('waiting') || item.eventType.contains('workshop')) {
      return Colors.deepPurpleAccent;
    }
    if (item.eventType.contains('report') || item.eventType.contains('service')) {
      return const Color.fromARGB(255, 255, 106, 0);
    }
    return Colors.blueGrey;
  }

  Future<void> _deleteEntry(HistoryEntryModel item) async {
    final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            backgroundColor: const Color(0xFF1A1A1A),
            title: const Text('Ta bort historikpost'),
            content: Text('Vill du ta bort "${item.title}" permanent?'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Avbryt')),
              ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Ta bort')),
            ],
          ),
        ) ??
        false;

    if (!confirmed) return;

    try {
      await ApiService.deleteHistoryEntry(widget.token, item.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Historikposten togs bort.')),
      );
      await _refresh();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Kunde inte ta bort historikposten: $e')),
      );
    }
  }

  Widget _buildCard(HistoryEntryModel item) {
    final color = _eventColor(item);
    final canDelete = _currentUser?.canManageVehicles ?? false;
    final meta = <String>[
      if (item.performedByName.isNotEmpty) item.performedByName,
      if (item.performedByRole.isNotEmpty) item.performedByRole,
      _formatDate(item.createdAt),
    ].join(' • ');

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 12,
            height: 12,
            margin: const EdgeInsets.only(top: 4),
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                          ),
                          if (_isGlobalView && item.registrationNumber.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              item.vehicle,
                              style: const TextStyle(color: Colors.white60, fontSize: 12),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (canDelete)
                      IconButton(
                        tooltip: 'Ta bort historikpost',
                        onPressed: () => _deleteEntry(item),
                        icon: const Icon(Icons.delete_outline, size: 20),
                      ),
                  ],
                ),
                if (item.description.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(item.description, style: const TextStyle(color: Colors.white70)),
                ],
                const SizedBox(height: 8),
                Text(meta, style: const TextStyle(color: Colors.white54, fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    final hint = _isGlobalView
        ? 'Sök på regnr, kategori, åtgärd eller t.ex. punktering'
        : 'Sök i historiken för detta fordon';

    return TextField(
      controller: _searchController,
      onChanged: _onSearchChanged,
      decoration: InputDecoration(
        labelText: _isGlobalView ? 'Sök i all historik' : 'Sök i historiken',
        hintText: hint,
        prefixIcon: const Icon(Icons.search),
        suffixIcon: _searchController.text.isEmpty
            ? null
            : IconButton(
                onPressed: () {
                  _searchController.clear();
                  _refresh();
                },
                icon: const Icon(Icons.clear),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: BrandAppBarTitle(title: 'Historik', subtitle: widget.title),
        actions: [
          AppTopMenuActions(
            token: widget.token,
            currentUser: _currentUser,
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
            onRefresh: (_) => _refresh(),
          ),
        ],
      ),
      body: FutureBuilder<List<HistoryEntryModel>>(
        future: _historyFuture,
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
                    const Text('Kunde inte hämta historik', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Text('${snapshot.error}', textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    ElevatedButton(onPressed: _refresh, child: const Text('Försök igen')),
                  ],
                ),
              ),
            );
          }

          final items = snapshot.data ?? const [];
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                _buildSearchBar(),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _HistoryChip(label: '${items.length} poster'),
                    if (_isGlobalView) const _HistoryChip(label: 'Alla fordon'),
                    if (!_isGlobalView) const _HistoryChip(label: 'Valt fordon'),
                  ],
                ),
                const SizedBox(height: 16),
                if (items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 120),
                    child: Column(
                      children: [
                        Icon(Icons.history, size: 48, color: Colors.white54),
                        SizedBox(height: 16),
                        Text('Ingen historik matchar sökningen', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                      ],
                    ),
                  )
                else
                  ...items.map(_buildCard),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _HistoryChip extends StatelessWidget {
  final String label;

  const _HistoryChip({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white10),
      ),
      child: Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }
}
