import 'package:flutter/material.dart';

import '../api_service.dart';
import '../widgets/app_branding.dart';
import '../widgets/top_nav_actions.dart';
import '../models/notification_model.dart';
import 'report_detail_screen.dart';
import 'workshop_board_screen.dart';
import 'manage_vehicles_screen.dart';
import 'quick_report_screen.dart';
import 'profile_settings_screen.dart';
import 'my_reports_screen.dart';
import 'dashboard_screen.dart';

class NotificationsScreen extends StatefulWidget {
  final String token;

  const NotificationsScreen({super.key, required this.token});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late Future<List<NotificationModel>> _notificationsFuture;

  @override
  void initState() {
    super.initState();
    _notificationsFuture = ApiService.getNotifications(widget.token);
  }

  Future<void> _refresh() async {
    final future = ApiService.getNotifications(widget.token);
    if (!mounted) return;
    setState(() {
      _notificationsFuture = future;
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

  Future<void> _openNotification(NotificationModel item) async {
    if (!item.readStatus) {
      try {
        await ApiService.markNotificationRead(widget.token, item.id);
      } catch (_) {}
    }

    if (!mounted) return;

    if (item.relatedReportId > 0) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ReportDetailScreen(
            reportId: item.relatedReportId,
            token: widget.token,
          ),
        ),
      );
    }

    if (!mounted) return;
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const BrandAppBarTitle(title: 'Notiser', subtitle: 'Systemuppdateringar'),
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
            onOpenNotifications: (_) async {},
            onOpenMyReports: (_) async => Navigator.push(context, MaterialPageRoute(builder: (_) => MyReportsScreen(token: widget.token))),
            onOpenQuickReport: (_) async => Navigator.push(context, MaterialPageRoute(builder: (_) => QuickReportScreen(token: widget.token))),
            onOpenWorkshopBoard: (_) async => Navigator.push(context, MaterialPageRoute(builder: (_) => WorkshopBoardScreen(token: widget.token))),
            onOpenManageVehicles: (_) async => Navigator.push(context, MaterialPageRoute(builder: (_) => ManageVehiclesScreen(token: widget.token))),
            onOpenProfileSettings: (_) async => Navigator.push(context, MaterialPageRoute(builder: (_) => ProfileSettingsScreen(token: widget.token))),
            onRefresh: (_) => _refresh(),
          ),
        ],
      ),
      body: FutureBuilder<List<NotificationModel>>(
        future: _notificationsFuture,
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
                    const Text(
                      'Kunde inte hämta notiser',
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

          final items = snapshot.data ?? const [];
          return RefreshIndicator(
            onRefresh: _refresh,
            child: items.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(24),
                    children: const [
                      SizedBox(height: 120),
                      Icon(Icons.notifications_none, size: 48, color: Colors.white54),
                      SizedBox(height: 16),
                      Center(
                        child: Text(
                          'Inga notiser ännu',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                        ),
                      ),
                    ],
                  )
                : ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final item = items[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => _openNotification(item),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    if (!item.readStatus)
                                      Container(
                                        width: 10,
                                        height: 10,
                                        decoration: const BoxDecoration(
                                          color: Color.fromARGB(255, 255, 106, 0),
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    if (!item.readStatus) const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        item.title,
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                          color: item.readStatus ? Colors.white70 : Colors.white,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(item.message),
                                const SizedBox(height: 10),
                                Text(
                                  _formatDate(item.createdAt),
                                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          );
        },
      ),
    );
  }
}
