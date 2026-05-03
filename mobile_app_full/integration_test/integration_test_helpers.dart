import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app_full/models/app_user.dart';

Future<void> pumpIntegrationApp(
  WidgetTester tester,
  Widget child, {
  Size size = const Size(1600, 1200),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0B0B0B),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color.fromARGB(255, 255, 106, 0),
          brightness: Brightness.dark,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF101010),
          foregroundColor: Colors.white,
        ),
        useMaterial3: true,
      ),
      home: child,
    ),
  );
}

AppUser makeUser({
  int id = 1,
  String name = 'Testare',
  String email = 'test@example.com',
  String role = 'driver',
  bool canAccessWorkshopBoard = false,
  bool canManageUsers = false,
  bool canManageVehicles = false,
  bool canViewVehicleHistory = false,
}) {
  return AppUser(
    id: id,
    companyId: 1,
    companyName: 'ROCAB',
    name: name,
    email: email,
    role: role,
    permissions: <String, dynamic>{
      'canAccessWorkshopBoard': canAccessWorkshopBoard,
      'canManageUsers': canManageUsers,
      'canManageVehicles': canManageVehicles,
      'canViewVehicleHistory': canViewVehicleHistory,
      'canCreateReports': true,
    },
  );
}
