import 'package:flutter/material.dart';

import '../api_service.dart';
import '../models/app_user.dart';

class AppTopMenuActions extends StatefulWidget {
  final String token;
  final AppUser? currentUser;
  final Future<void> Function(AppUser? user)? onOpenHome;
  final Future<void> Function(AppUser? user)? onOpenNotifications;
  final Future<void> Function(AppUser? user)? onOpenMyReports;
  final Future<void> Function(AppUser? user)? onOpenQuickReport;
  final Future<void> Function(AppUser? user)? onOpenWorkshopBoard;
  final Future<void> Function(AppUser? user)? onOpenManageVehicles;
  final Future<void> Function(AppUser? user)? onOpenProfileSettings;
  final Future<void> Function(AppUser? user)? onRefresh;
  final Future<void> Function(AppUser? user)? onLogout;

  const AppTopMenuActions({
    super.key,
    required this.token,
    this.currentUser,
    this.onOpenHome,
    this.onOpenNotifications,
    this.onOpenMyReports,
    this.onOpenQuickReport,
    this.onOpenWorkshopBoard,
    this.onOpenManageVehicles,
    this.onOpenProfileSettings,
    this.onRefresh,
    this.onLogout,
  });

  @override
  State<AppTopMenuActions> createState() => _AppTopMenuActionsState();
}

class _AppTopMenuActionsState extends State<AppTopMenuActions> {
  AppUser? _resolvedUser;

  @override
  void initState() {
    super.initState();
    _resolvedUser = widget.currentUser;
    if (_resolvedUser == null) {
      _loadUser();
    }
  }

  Future<void> _loadUser() async {
    try {
      final user = await ApiService.getCurrentUser(widget.token);
      if (!mounted) return;
      setState(() {
        _resolvedUser = user;
      });
    } catch (_) {}
  }

  Future<void> _run(Future<void> Function(AppUser? user)? callback) async {
    if (callback == null) return;
    await callback(_resolvedUser);
  }

  List<_TopActionItem> _items() {
    final user = _resolvedUser;
    return [
      if (widget.onOpenHome != null)
        _TopActionItem('Startsida', Icons.home_outlined, () => _run(widget.onOpenHome)),
      if (widget.onOpenNotifications != null)
        _TopActionItem('Notiser', Icons.notifications_none, () => _run(widget.onOpenNotifications)),
      if (widget.onOpenMyReports != null)
        _TopActionItem('Mina rapporter', Icons.assignment_outlined, () => _run(widget.onOpenMyReports)),
      if (widget.onOpenQuickReport != null)
        _TopActionItem('Rapportera fel', Icons.report_problem_outlined, () => _run(widget.onOpenQuickReport)),
      if (widget.onOpenWorkshopBoard != null && (user?.canAccessWorkshopBoard ?? false))
        _TopActionItem('Verkstadstavla', Icons.view_kanban_outlined, () => _run(widget.onOpenWorkshopBoard)),
      if (widget.onOpenManageVehicles != null && (user?.canManageVehicles ?? false))
        _TopActionItem('Hantera fordon', Icons.tune_outlined, () => _run(widget.onOpenManageVehicles)),
      if (widget.onOpenProfileSettings != null)
        _TopActionItem('Profil & inställningar', Icons.person_outline, () => _run(widget.onOpenProfileSettings)),
      if (widget.onRefresh != null)
        _TopActionItem('Uppdatera', Icons.refresh, () => _run(widget.onRefresh)),
      if (widget.onLogout != null)
        _TopActionItem('Logga ut', Icons.logout, () => _run(widget.onLogout)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final items = _items();
    if (items.isEmpty) return const SizedBox.shrink();

    final width = MediaQuery.of(context).size.width;
    final isCompactMobile = width < 1200;

    if (width >= 1360) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final item in items)
            IconButton(
              tooltip: item.label,
              onPressed: item.onPressed,
              icon: Icon(item.icon),
            ),
        ],
      );
    }

    if (isCompactMobile) {
      return PopupMenuButton<int>(
        tooltip: 'Meny',
        icon: const Icon(Icons.menu),
        onSelected: (index) => items[index].onPressed(),
        itemBuilder: (context) => [
          for (int i = 0; i < items.length; i++)
            PopupMenuItem<int>(
              value: i,
              child: Row(
                children: [
                  Icon(items[i].icon, size: 20),
                  const SizedBox(width: 10),
                  Expanded(child: Text(items[i].label)),
                ],
              ),
            ),
        ],
      );
    }

    final inline = items.take(2).toList();
    final overflow = items.skip(2).toList();

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final item in inline)
          IconButton(
            tooltip: item.label,
            onPressed: item.onPressed,
            icon: Icon(item.icon),
          ),
        if (overflow.isNotEmpty)
          PopupMenuButton<int>(
            tooltip: 'Meny',
            icon: const Icon(Icons.more_vert),
            onSelected: (index) => overflow[index].onPressed(),
            itemBuilder: (context) => [
              for (int i = 0; i < overflow.length; i++)
                PopupMenuItem<int>(
                  value: i,
                  child: Row(
                    children: [
                      Icon(overflow[i].icon, size: 20),
                      const SizedBox(width: 10),
                      Expanded(child: Text(overflow[i].label)),
                    ],
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _TopActionItem {
  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  const _TopActionItem(this.label, this.icon, this.onPressed);
}
