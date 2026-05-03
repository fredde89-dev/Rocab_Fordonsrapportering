import 'package:flutter/material.dart';

import '../api_service.dart';
import '../widgets/app_branding.dart';
import '../widgets/top_nav_actions.dart';
import '../models/report_model.dart';
import '../utils/vehicle_type_utils.dart';
import 'report_detail_screen.dart';
import 'workshop_board_screen.dart';
import 'manage_vehicles_screen.dart';
import 'quick_report_screen.dart';
import 'profile_settings_screen.dart';
import 'notifications_screen.dart';
import 'dashboard_screen.dart';

class MyReportsScreen extends StatefulWidget {
  final String token;

  const MyReportsScreen({super.key, required this.token});

  @override
  State<MyReportsScreen> createState() => _MyReportsScreenState();
}

class _MyReportsScreenState extends State<MyReportsScreen> {
  late Future<List<ReportModel>> reports;

  @override
  void initState() {
    super.initState();
    reports = ApiService.getMyReports(widget.token);
  }

  Future<void> refreshReports() async {
    final future = ApiService.getMyReports(widget.token);

    if (!mounted) return;

    setState(() {
      reports = future;
    });

    await future;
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

  DateTime _safeDate(String value) {
    try {
      return DateTime.parse(value);
    } catch (_) {
      return DateTime.fromMillisecondsSinceEpoch(0);
    }
  }

  Widget buildStatusChip(String status) {
    final color = getStatusColor(status);
    final label = getStatusLabel(status);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3)),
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

  Widget buildMetaRow({
    required IconData icon,
    required String label,
    required String value,
    Color? valueColor,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: Colors.grey.shade600),
        const SizedBox(width: 8),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: const TextStyle(fontSize: 13, color: Colors.grey),
              children: [
                TextSpan(
                  text: '$label: ',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                TextSpan(
                  text: value,
                  style: TextStyle(color: valueColor ?? Colors.grey.shade300),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTypeHeader(String type, int count) {
    final label = vehicleTypeLabel(type, plural: true);
    final icon = vehicleTypeIcon(type);

    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 10),
      child: Row(
        children: [
          Container(
            height: 38,
            width: 38,
            decoration: BoxDecoration(
              color: Colors.orange.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.orange.withValues(alpha: 0.24)),
            ),
            child: Icon(icon, size: 20, color: Colors.orangeAccent),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                Text(
                  count == 1 ? '1 rapport' : '$count rapporter',
                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget buildReportCard(ReportModel report) {
    final fixedText = report.fixedAt.isNotEmpty
        ? formatDate(report.fixedAt)
        : (report.status.toLowerCase() == 'done' ? 'Markerad som klar' : 'Inte klar ännu');
    final normalizedType = normalizeVehicleType(report.vehicleType);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () async {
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
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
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
                          report.category.isNotEmpty ? report.category : 'Okänd kategori',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (report.vehicle.isNotEmpty)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(vehicleTypeIcon(normalizedType), size: 16),
                                  const SizedBox(width: 6),
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(maxWidth: 320),
                                    child: Text(
                                      report.vehicle,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 13, color: Colors.grey),
                                    ),
                                  ),
                                ],
                              ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.06),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                vehicleTypeLabel(normalizedType),
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  buildStatusChip(report.status),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                report.description.isNotEmpty ? report.description : 'Ingen beskrivning',
                style: const TextStyle(fontSize: 14),
              ),
              const SizedBox(height: 14),
              buildMetaRow(
                icon: Icons.schedule,
                label: 'Rapporterad',
                value: formatDate(report.createdAt),
              ),
              const SizedBox(height: 8),
              buildMetaRow(
                icon: Icons.build_circle_outlined,
                label: 'Åtgärdad',
                value: fixedText,
                valueColor: report.fixedAt.isNotEmpty ? Colors.greenAccent : null,
              ),
              if (report.assignedToName.isNotEmpty) ...[
                const SizedBox(height: 8),
                buildMetaRow(
                  icon: Icons.person_outline,
                  label: 'Ansvarig',
                  value: report.assignedToName,
                ),
              ],
              if (report.hasFixDescription) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.green.withValues(alpha: 0.22)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Åtgärd',
                        style: TextStyle(fontWeight: FontWeight.bold, color: Colors.greenAccent),
                      ),
                      const SizedBox(height: 6),
                      Text(report.fixDescription),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  if (report.hasImage)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.orange.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.photo_library_outlined, size: 16),
                          const SizedBox(width: 6),
                          Text(
                            report.imageCount <= 1 ? '1 bild' : '${report.imageCount} bilder',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.grey.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text('Ingen bild'),
                    ),
                  const Spacer(),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildGroupedReports(List<ReportModel> input) {
    final reports = List<ReportModel>.from(input)
      ..sort((a, b) {
        final typeCompare = vehicleTypeSortValue(a.vehicleType).compareTo(vehicleTypeSortValue(b.vehicleType));
        if (typeCompare != 0) return typeCompare;
        return _safeDate(b.createdAt).compareTo(_safeDate(a.createdAt));
      });

    final groups = <String, List<ReportModel>>{};
    for (final report in reports) {
      final type = normalizeVehicleType(report.vehicleType).isEmpty ? 'okänd' : normalizeVehicleType(report.vehicleType);
      groups.putIfAbsent(type, () => <ReportModel>[]).add(report);
    }

    final orderedTypes = sortVehicleTypes(groups.keys.where((type) => type != 'okänd'));
    if (groups.containsKey('okänd')) {
      orderedTypes.add('okänd');
    }

    final widgets = <Widget>[];
    for (final type in orderedTypes) {
      final items = groups[type] ?? const <ReportModel>[];
      widgets.add(_buildTypeHeader(type, items.length));
      widgets.addAll(items.map(buildReportCard));
    }
    return widgets;
  }

  Widget buildErrorState(Object error) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 80),
        const Icon(Icons.error_outline, size: 48, color: Colors.redAccent),
        const SizedBox(height: 16),
        const Center(
          child: Text(
            'Kunde inte hämta rapporter',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: Text(
            error.toString(),
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.grey),
          ),
        ),
        const SizedBox(height: 20),
        ElevatedButton(
          onPressed: () {
            setState(() {
              reports = ApiService.getMyReports(widget.token);
            });
          },
          child: const Text('Försök igen'),
        ),
      ],
    );
  }

  Widget buildEmptyState() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(24),
      children: const [
        SizedBox(height: 100),
        Icon(Icons.assignment_outlined, size: 48, color: Colors.grey),
        SizedBox(height: 16),
        Center(
          child: Text(
            'Du har inga rapporter än',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
        ),
        SizedBox(height: 8),
        Center(
          child: Text(
            'När du rapporterar fel på ett fordon dyker de upp här.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const BrandAppBarTitle(title: 'Mina rapporter', subtitle: 'Följ dina felrapporter'),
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
            onOpenMyReports: (_) async {},
            onOpenQuickReport: (_) async => Navigator.push(context, MaterialPageRoute(builder: (_) => QuickReportScreen(token: widget.token))),
            onOpenWorkshopBoard: (_) async => Navigator.push(context, MaterialPageRoute(builder: (_) => WorkshopBoardScreen(token: widget.token))),
            onOpenManageVehicles: (_) async => Navigator.push(context, MaterialPageRoute(builder: (_) => ManageVehiclesScreen(token: widget.token))),
            onOpenProfileSettings: (_) async => Navigator.push(context, MaterialPageRoute(builder: (_) => ProfileSettingsScreen(token: widget.token))),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: refreshReports,
        child: FutureBuilder<List<ReportModel>>(
          future: reports,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.hasError) {
              return buildErrorState(snapshot.error!);
            }

            final data = snapshot.data ?? const <ReportModel>[];
            if (data.isEmpty) {
              return buildEmptyState();
            }

            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: _buildGroupedReports(data),
            );
          },
        ),
      ),
    );
  }
}
