import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app_full/screens/vehicles_screen.dart';

import '../test_helpers.dart';

void main() {
  group('VehiclesScreen', () {
    testWidgets(
      'uses initial filters and shows compact grouped table on wide screens',
      (tester) async {
        final user = makeUser(
          name: 'Robin',
          role: 'admin',
          canAccessWorkshopBoard: true,
          canManageVehicles: true,
          canViewVehicleHistory: true,
        );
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
            'token': token,
            'search': search,
            'type': type,
            'status': status,
            'includeArchived': includeArchived,
            'sortBy': sortBy,
            'descending': descending,
          });

          return <Map<String, dynamic>>[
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
              'type': 'lastbil',
              'status': 'workshop',
              'open_reports_count': 1,
              'planned_services_count': 3,
            },
          ];
        }

        await pumpTestApp(
          tester,
          VehiclesScreen(
            token: 'token',
            currentUser: user,
            initialTypeFilter: 'släp',
            initialStatusFilter: 'fault',
            initialSort: 'planned_services',
            initialCompactView: true,
            loadVehicles: loadVehicles,
          ),
        );

        await tester.pump();
        await tester.pumpAndSettle();

        expect(calls, hasLength(1));
        expect(calls.single['type'], 'släp');
        expect(calls.single['status'], 'fault');
        expect(calls.single['sortBy'], 'planned_services');
        expect(calls.single['includeArchived'], isFalse);
        expect(calls.single['descending'], isFalse);

        expect(find.text('3 träffar'), findsOneWidget);
        expect(find.text('1 med fel'), findsOneWidget);
        expect(find.text('1 i verkstad'), findsOneWidget);
        expect(find.text('1 OK'), findsOneWidget);
        expect(find.text('Lastbilar'), findsOneWidget);
        expect(find.text('Släp'), findsWidgets);
        expect(find.text('Regnr'), findsWidgets);
        expect(find.text('Öppna'), findsWidgets);
        expect(find.text('Historik'), findsOneWidget);
        expect(find.text('Hantera fordon'), findsOneWidget);
        expect(find.text('ABC123'), findsOneWidget);
        expect(find.text('DEF456'), findsOneWidget);
        expect(find.text('GHI789'), findsOneWidget);
      },
    );

    testWidgets('shows empty state when no vehicles match the filters', (
      tester,
    ) async {
      final user = makeUser(name: 'Lisa');

      await pumpTestApp(
        tester,
        VehiclesScreen(
          token: 'token',
          currentUser: user,
          loadVehicles:
              (
                String token, {
                String? search,
                String? type,
                String? status,
                bool includeArchived = false,
                String? sortBy,
                bool descending = false,
              }) async => <Map<String, dynamic>>[],
          loadCurrentUser: (_) async => user,
        ),
      );

      await tester.pump();
      await tester.pumpAndSettle();

      expect(find.text('Inga fordon matchar filtren'), findsOneWidget);
      expect(
        find.text(
          'Prova att söka på annat regnummer, byt typ eller visa arkiverade fordon.',
        ),
        findsOneWidget,
      );
      expect(find.text('Rensa filter'), findsOneWidget);
    });
  });
}
