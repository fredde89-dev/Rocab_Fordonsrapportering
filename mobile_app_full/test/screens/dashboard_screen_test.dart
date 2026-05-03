import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app_full/models/notification_model.dart';
import 'package:mobile_app_full/screens/dashboard_screen.dart';

import '../test_helpers.dart';

void main() {
  group('DashboardScreen', () {
    testWidgets('shows driver-focused overview for driver-only users', (
      tester,
    ) async {
      final user = makeUser(name: 'Lisa', role: 'driver');

      await pumpTestApp(
        tester,
        DashboardScreen(
          token: 'token',
          currentUser: user,
          loadVehicles: (_) async => <Map<String, dynamic>>[
            {
              'id': 1,
              'registration_number': 'ABC123',
              'type': 'lastbil',
              'status': 'ok',
              'open_reports_count': 0,
              'planned_services_count': 1,
            },
            {
              'id': 2,
              'registration_number': 'DEF456',
              'type': 'släp',
              'status': 'fault',
              'open_reports_count': 2,
              'planned_services_count': 0,
            },
          ],
          loadCurrentUser: (_) async => user,
          loadMyReports: (_) async => <int>[1, 2, 3],
          loadWorkshopReports: (_) async => <int>[99],
          loadNotifications: (_) async => const <NotificationModel>[
            NotificationModel(
              id: 1,
              title: 'Ny',
              message: 'Oläst',
              type: 'report',
              readStatus: false,
              relatedReportId: 1,
              relatedVehicleId: 1,
              createdAt: '2026-04-23T10:00:00Z',
            ),
            NotificationModel(
              id: 2,
              title: 'Läst',
              message: 'Klar',
              type: 'report',
              readStatus: true,
              relatedReportId: 2,
              relatedVehicleId: 2,
              createdAt: '2026-04-23T11:00:00Z',
            ),
          ],
        ),
      );

      await tester.pump();
      await tester.pumpAndSettle();

      expect(find.text('Hej Lisa'), findsOneWidget);
      expect(
        find.text('Här ser du dina viktigaste lägen direkt.'),
        findsOneWidget,
      );
      expect(find.text('Mina öppna rapporter'), findsOneWidget);
      expect(find.text('Olästa notiser'), findsOneWidget);
      expect(find.text('Planerad service'), findsNothing);
      expect(find.text('Verkstadstavla'), findsNothing);
      expect(find.text('Hantera fordon'), findsNothing);
      expect(find.text('Hantera användare'), findsNothing);
      expect(find.text('OK 1'), findsOneWidget);
      expect(find.text('Fel 1'), findsOneWidget);
      expect(find.text('Lastbilar (1)'), findsOneWidget);
      expect(find.text('Släp (1)'), findsOneWidget);
    });

    testWidgets(
      'shows admin overview, status badges and management shortcuts',
      (tester) async {
        final user = makeUser(
          name: 'Robin',
          role: 'admin',
          canAccessWorkshopBoard: true,
          canManageUsers: true,
          canManageVehicles: true,
        );

        await pumpTestApp(
          tester,
          DashboardScreen(
            token: 'token',
            currentUser: user,
            loadVehicles: (_) async => <Map<String, dynamic>>[
              {
                'id': 1,
                'registration_number': 'ABC123',
                'type': 'lastbil',
                'status': 'ok',
                'open_reports_count': 0,
                'planned_services_count': 1,
              },
              {
                'id': 2,
                'registration_number': 'DEF456',
                'type': 'släp',
                'status': 'fault',
                'open_reports_count': 2,
                'planned_services_count': 0,
              },
              {
                'id': 3,
                'registration_number': 'GHI789',
                'type': 'maskin',
                'status': 'workshop',
                'open_reports_count': 1,
                'planned_services_count': 2,
              },
              {
                'id': 4,
                'registration_number': 'JKL012',
                'type': 'personbil',
                'status': 'do_not_use',
                'open_reports_count': 0,
                'planned_services_count': 0,
              },
            ],
            loadCurrentUser: (_) async => user,
            loadMyReports: (_) async => <int>[1],
            loadWorkshopReports: (_) async => <int>[1, 2, 3, 4, 5],
            loadNotifications: (_) async => const <NotificationModel>[
              NotificationModel(
                id: 1,
                title: 'Ny',
                message: 'Oläst',
                type: 'report',
                readStatus: false,
                relatedReportId: 1,
                relatedVehicleId: 1,
                createdAt: '2026-04-23T10:00:00Z',
              ),
              NotificationModel(
                id: 2,
                title: 'Ny',
                message: 'Oläst',
                type: 'report',
                readStatus: false,
                relatedReportId: 2,
                relatedVehicleId: 2,
                createdAt: '2026-04-23T11:00:00Z',
              ),
              NotificationModel(
                id: 3,
                title: 'Läst',
                message: 'Klar',
                type: 'report',
                readStatus: true,
                relatedReportId: 3,
                relatedVehicleId: 3,
                createdAt: '2026-04-23T12:00:00Z',
              ),
            ],
          ),
        );

        await tester.pump();
        await tester.pumpAndSettle();

        expect(
          find.text('Snabb överblick över fordon, fel och verkstadsläget.'),
          findsOneWidget,
        );
        expect(find.text('Verkstadstavla'), findsOneWidget);
        expect(find.text('Hantera fordon'), findsOneWidget);
        expect(find.text('Hantera användare'), findsOneWidget);
        expect(find.text('Med öppna fel'), findsOneWidget);
        expect(find.text('Planerad service'), findsOneWidget);
        expect(find.text('OK 1'), findsOneWidget);
        expect(find.text('Fel 1'), findsOneWidget);
        expect(find.text('Verkstad 1'), findsOneWidget);
        expect(find.text('Kör ej 1'), findsOneWidget);
        expect(find.text('Maskiner (1)'), findsOneWidget);
        expect(find.text('Personbilar (1)'), findsOneWidget);
      },
    );
  });
}
