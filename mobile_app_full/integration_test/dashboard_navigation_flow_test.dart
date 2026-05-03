import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mobile_app_full/models/app_user.dart';
import 'package:mobile_app_full/models/notification_model.dart';
import 'package:mobile_app_full/screens/dashboard_screen.dart';
import 'package:mobile_app_full/screens/vehicles_screen.dart';

import 'integration_test_helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'navigates from dashboard quick actions and status badges to vehicles',
    (tester) async {
      final user = makeUser(
        name: 'Robin',
        role: 'admin',
        canAccessWorkshopBoard: true,
        canManageUsers: true,
        canManageVehicles: true,
        canViewVehicleHistory: true,
      );

      final allVehicles = <Map<String, dynamic>>[
        {
          'id': 1,
          'registration_number': 'ABC123',
          'brand': 'Scania',
          'model': 'R500',
          'year': 2024,
          'type': 'lastbil',
          'status': 'ok',
          'open_reports_count': 0,
          'planned_services_count': 1,
        },
        {
          'id': 2,
          'registration_number': 'DEF456',
          'brand': 'Närko',
          'model': 'Trailer',
          'year': 2023,
          'type': 'släp',
          'status': 'fault',
          'open_reports_count': 2,
          'planned_services_count': 0,
        },
        {
          'id': 3,
          'registration_number': 'GHI789',
          'brand': 'Volvo',
          'model': 'FE',
          'year': 2022,
          'type': 'maskin',
          'status': 'workshop',
          'open_reports_count': 1,
          'planned_services_count': 2,
        },
      ];

      final vehicleScreenBuilds = <Map<String, Object?>>[];

      Future<List<dynamic>> loadVehiclesForList(
        String token, {
        String? search,
        String? type,
        String? status,
        bool includeArchived = false,
        String? sortBy,
        bool descending = false,
      }) async {
        Iterable<Map<String, dynamic>> results = allVehicles;

        if (status != null && status.isNotEmpty && status != 'alla') {
          results = results.where((vehicle) => vehicle['status'] == status);
        }
        if (type != null && type.isNotEmpty && type != 'alla') {
          results = results.where((vehicle) => vehicle['type'] == type);
        }

        return results.toList();
      }

      await pumpIntegrationApp(
        tester,
        DashboardScreen(
          token: 'token',
          currentUser: user,
          loadVehicles: (_) async => allVehicles,
          loadCurrentUser: (_) async => user,
          loadWorkshopReports: (_) async => <int>[1, 2, 3],
          loadMyReports: (_) async => <int>[1],
          loadNotifications: (_) async => const <NotificationModel>[
            NotificationModel(
              id: 1,
              title: 'Ny notis',
              message: 'Oläst',
              type: 'report',
              readStatus: false,
              relatedReportId: 1,
              relatedVehicleId: 2,
              createdAt: '2026-04-23T08:00:00Z',
            ),
          ],
          buildVehiclesScreen:
              ({
                required String token,
                required AppUser currentUser,
                String? initialStatusFilter,
                String? initialTypeFilter,
                String? initialSort,
                required bool initialCompactView,
              }) {
                vehicleScreenBuilds.add(<String, Object?>{
                  'status': initialStatusFilter,
                  'type': initialTypeFilter,
                  'sort': initialSort,
                  'compact': initialCompactView,
                });
                return VehiclesScreen(
                  token: token,
                  currentUser: currentUser,
                  initialStatusFilter: initialStatusFilter,
                  initialTypeFilter: initialTypeFilter,
                  initialSort: initialSort,
                  initialCompactView: initialCompactView,
                  loadVehicles: loadVehiclesForList,
                  loadCurrentUser: (_) async => currentUser,
                );
              },
        ),
      );

      await tester.pump();
      await tester.pumpAndSettle();

      expect(find.text('Hej Robin'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey('dashboard.quick_action.vehicles')),
      );
      await tester.pumpAndSettle();

      expect(find.byType(VehiclesScreen), findsOneWidget);
      expect(find.text('3 träffar'), findsOneWidget);
      expect(vehicleScreenBuilds.first['status'], isNull);
      expect(vehicleScreenBuilds.first['type'], isNull);
      expect(vehicleScreenBuilds.first['compact'], isTrue);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.text('Startsida'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('dashboard.status.fault')));
      await tester.pumpAndSettle();

      expect(find.text('1 träffar'), findsOneWidget);
      expect(find.text('DEF456'), findsOneWidget);
      expect(find.text('ABC123'), findsNothing);
      expect(vehicleScreenBuilds.last['status'], 'fault');
      expect(vehicleScreenBuilds.last['compact'], isTrue);
    },
  );

  testWidgets('applies, combines and clears vehicle filters', (tester) async {
    final user = makeUser(
      name: 'Robin',
      role: 'admin',
      canAccessWorkshopBoard: true,
      canManageVehicles: true,
      canViewVehicleHistory: true,
    );

    final allVehicles = <Map<String, dynamic>>[
      {
        'id': 1,
        'registration_number': 'ABC123',
        'brand': 'Scania',
        'model': 'R500',
        'year': 2024,
        'type': 'lastbil',
        'status': 'ok',
        'open_reports_count': 0,
        'planned_services_count': 1,
        'is_archived': false,
      },
      {
        'id': 2,
        'registration_number': 'DEF456',
        'brand': 'Närko',
        'model': 'Trailer',
        'year': 2023,
        'type': 'släp',
        'status': 'fault',
        'open_reports_count': 2,
        'planned_services_count': 0,
        'is_archived': false,
      },
      {
        'id': 3,
        'registration_number': 'GHI789',
        'brand': 'Volvo',
        'model': 'FE',
        'year': 2022,
        'type': 'lastbil',
        'status': 'workshop',
        'open_reports_count': 1,
        'planned_services_count': 3,
        'is_archived': false,
      },
      {
        'id': 4,
        'registration_number': 'JKL012',
        'brand': 'Scania',
        'model': 'S560',
        'year': 2021,
        'type': 'lastbil',
        'status': 'fault',
        'open_reports_count': 1,
        'planned_services_count': 0,
        'is_archived': true,
      },
    ];

    final calls = <Map<String, Object?>>[];

    Future<List<dynamic>> loadVehicles(
      String token, {
      String? search,
      String? type,
      String? status,
      bool includeArchived = false,
      String? sortBy,
      bool descending = false,
    }) async {
      calls.add(<String, Object?>{
        'search': search,
        'type': type,
        'status': status,
        'includeArchived': includeArchived,
        'sortBy': sortBy,
        'descending': descending,
      });

      Iterable<Map<String, dynamic>> results = allVehicles;
      if (!includeArchived) {
        results = results.where((vehicle) => vehicle['is_archived'] != true);
      }
      if (search != null && search.trim().isNotEmpty) {
        final query = search.trim().toLowerCase();
        results = results.where(
          (vehicle) =>
              (vehicle['registration_number']?.toString().toLowerCase() ?? '')
                  .contains(query),
        );
      }
      if (type != null && type.isNotEmpty && type != 'alla') {
        results = results.where((vehicle) => vehicle['type'] == type);
      }
      if (status != null && status.isNotEmpty && status != 'alla') {
        results = results.where((vehicle) => vehicle['status'] == status);
      }

      final list = results.toList();
      if (sortBy == 'planned_services') {
        list.sort((a, b) {
          final left = a['planned_services_count'] as int? ?? 0;
          final right = b['planned_services_count'] as int? ?? 0;
          return descending ? right.compareTo(left) : left.compareTo(right);
        });
      }

      return list;
    }

    await pumpIntegrationApp(
      tester,
      VehiclesScreen(
        token: 'token',
        currentUser: user,
        loadVehicles: loadVehicles,
        loadCurrentUser: (_) async => user,
      ),
    );

    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('3 träffar'), findsOneWidget);
    expect(find.text('ABC123'), findsOneWidget);
    expect(find.text('DEF456'), findsOneWidget);
    expect(find.text('GHI789'), findsOneWidget);
    expect(find.text('JKL012'), findsNothing);

    await tester.tap(
      find.byKey(const ValueKey('vehicles.filter.include_archived')),
    );
    await tester.pumpAndSettle();

    expect(find.text('4 träffar'), findsOneWidget);
    expect(find.text('1 arkiverade'), findsOneWidget);
    expect(calls.last['includeArchived'], isTrue);
    expect(find.text('JKL012'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('vehicles.search')),
      'DEF',
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(find.text('1 träffar'), findsOneWidget);
    expect(find.text('DEF456'), findsOneWidget);
    expect(calls.last['search'], 'DEF');

    await tester.tap(find.byKey(const ValueKey('vehicles.filter.clear')));
    await tester.pumpAndSettle();

    expect(find.text('3 träffar'), findsOneWidget);
    expect(find.text('JKL012'), findsNothing);
    expect(calls.last['search'], '');
    expect(calls.last['type'], 'alla');
    expect(calls.last['status'], 'alla');
    expect(calls.last['includeArchived'], isFalse);

    await _selectDropdownValue(
      tester,
      const ValueKey('vehicles.filter.type'),
      'Lastbilar',
    );
    expect(find.text('2 träffar'), findsOneWidget);
    expect(find.text('ABC123'), findsOneWidget);
    expect(find.text('GHI789'), findsOneWidget);
    expect(find.text('DEF456'), findsNothing);
    expect(calls.last['type'], 'lastbil');

    await _selectDropdownValue(
      tester,
      const ValueKey('vehicles.filter.status'),
      'Verkstad',
    );
    expect(find.text('1 träffar'), findsOneWidget);
    expect(find.text('GHI789'), findsOneWidget);
    expect(find.text('ABC123'), findsNothing);
    expect(calls.last['status'], 'workshop');

    await _selectDropdownValue(
      tester,
      const ValueKey('vehicles.filter.sort'),
      'Planerad service',
    );
    await tester.tap(
      find.byKey(const ValueKey('vehicles.filter.sort_direction')),
    );
    await tester.pumpAndSettle();

    expect(calls.last['sortBy'], 'planned_services');
    expect(calls.last['descending'], isTrue);
  });
}

Future<void> _selectDropdownValue(
  WidgetTester tester,
  Key dropdownKey,
  String itemText,
) async {
  await tester.tap(find.byKey(dropdownKey));
  await tester.pumpAndSettle();
  await tester.tap(find.text(itemText).last);
  await tester.pumpAndSettle();
}
