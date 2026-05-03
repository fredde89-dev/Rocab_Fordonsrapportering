import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'models/app_user.dart';
import 'models/assignable_user.dart';
import 'models/history_entry_model.dart';
import 'models/notification_model.dart';
import 'models/report_model.dart';
import 'models/service_item.dart';
import 'models/user_summary_model.dart';
import 'models/vehicle_detail_model.dart';

class ApiService {
  // Byt API-adress vid build/deploy med:
  // flutter build web --dart-define=API_BASE_URL=https://DIN-BACKEND-URL
  // flutter build apk --dart-define=API_BASE_URL=https://DIN-BACKEND-URL
  //
  // Viktigt: den tidigare localhost-fallbacken slog ut inloggning på mobil/webb
  // när appen byggdes utan --dart-define. Därför pekar standardvärdet nu mot
  // den live-backend som används i projektet, men kan fortfarande skrivas över
  // vid lokal utveckling.
  static const serverUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://fordonsrapportering-api.onrender.com',
  );
  static const _authTokenKey = 'auth_token';
  static const _savedEmailKey = 'saved_email';
  static const _rememberEmailKey = 'remember_email';
  static const _keepSignedInKey = 'keep_signed_in';

  static String get _normalizedServerUrl => serverUrl.endsWith('/')
      ? serverUrl.substring(0, serverUrl.length - 1)
      : serverUrl;

  static String get baseUrl => '$_normalizedServerUrl/api';

  static bool _looksLikeHtml(String body) {
    final trimmed = body.trimLeft().toLowerCase();
    return trimmed.startsWith('<!doctype html') ||
        trimmed.startsWith('<html') ||
        trimmed.startsWith('<head') ||
        trimmed.startsWith('<body') ||
        trimmed.startsWith('<meta ');
  }

  static String _errorMessage(http.Response response, String fallback) {
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        final message = decoded['message']?.toString();
        if (message != null && message.trim().isNotEmpty) {
          return message.trim();
        }
      }
    } catch (_) {}

    final body = response.body.trim();
    if (body.isEmpty) return fallback;
    if (response.statusCode == 503) {
      return '$fallback: servern startar eller är tillfälligt otillgänglig. Försök igen om en liten stund.';
    }
    if (response.statusCode >= 500) {
      return '$fallback: serverfel (${response.statusCode}). Försök igen om en liten stund.';
    }
    if (_looksLikeHtml(body)) {
      return '$fallback: oväntat svar från servern (${response.statusCode}).';
    }
    return '$fallback: $body';
  }

  static String _friendlyRequestError(Object error, String fallback) {
    if (error is TimeoutException) {
      return '$fallback: timeout mot servern';
    }
    if (error is http.ClientException) {
      return '$fallback: ingen kontakt med servern';
    }

    final text = error.toString();
    if (text.contains('XMLHttpRequest error') ||
        text.contains('Failed to fetch')) {
      return '$fallback: ingen kontakt med servern eller blockerad CORS';
    }

    return '$fallback: ${text.replaceFirst('Exception: ', '').trim()}';
  }

  static Future<Map<String, dynamic>> login(
    String email,
    String password,
  ) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/auth/login'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'email': email.trim().toLowerCase(),
              'password': password,
            }),
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }

      throw Exception(_errorMessage(response, 'Login misslyckades'));
    } catch (error) {
      throw Exception(_friendlyRequestError(error, 'Login misslyckades'));
    }
  }

  static Future<void> saveLoginPreferences({
    required String email,
    required bool rememberEmail,
    required bool keepSignedIn,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_rememberEmailKey, rememberEmail);
    await prefs.setBool(_keepSignedInKey, keepSignedIn);
    if (rememberEmail && email.trim().isNotEmpty) {
      await prefs.setString(_savedEmailKey, email.trim().toLowerCase());
    } else {
      await prefs.remove(_savedEmailKey);
    }
  }

  static Future<String?> getSavedEmail() async {
    final prefs = await SharedPreferences.getInstance();
    final rememberEmail = prefs.getBool(_rememberEmailKey) ?? false;
    if (!rememberEmail) return null;
    return prefs.getString(_savedEmailKey);
  }

  static Future<bool> shouldKeepSignedIn() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keepSignedInKey) ?? false;
  }

  static Future<void> saveToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_authTokenKey, token);
  }

  static Future<String?> getSavedToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_authTokenKey);
  }

  static Future<void> clearSavedToken() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_authTokenKey);
  }

  static Map<String, String> authHeaders(String token) {
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  static Future<List<dynamic>> getVehicles(
    String token, {
    String? search,
    String? type,
    String? status,
    bool includeArchived = false,
    String? sortBy,
    bool descending = false,
  }) async {
    final queryParameters = <String, String>{};
    if (search != null && search.trim().isNotEmpty) {
      queryParameters['search'] = search.trim();
    }
    if (type != null && type.trim().isNotEmpty && type != 'alla') {
      queryParameters['type'] = type.trim();
    }
    if (status != null && status.trim().isNotEmpty && status != 'alla') {
      queryParameters['status'] = status.trim();
    }
    if (includeArchived) {
      queryParameters['include_archived'] = 'true';
    }
    if (sortBy != null && sortBy.trim().isNotEmpty) {
      queryParameters['sort_by'] = sortBy.trim();
      queryParameters['sort_order'] = descending ? 'desc' : 'asc';
    }

    final uri = Uri.parse('$baseUrl/vehicles').replace(
      queryParameters: queryParameters.isEmpty ? null : queryParameters,
    );
    final response = await http.get(uri, headers: authHeaders(token));

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as List<dynamic>;
    }

    throw Exception(_errorMessage(response, 'Kunde inte hämta fordon'));
  }

  static Future<VehicleDetailModel> getVehicleDetail(
    int vehicleId,
    String token,
  ) async {
    final response = await http.get(
      Uri.parse('$baseUrl/vehicles/$vehicleId'),
      headers: authHeaders(token),
    );

    if (response.statusCode == 200) {
      return VehicleDetailModel.fromJson(
        jsonDecode(response.body) as Map<String, dynamic>,
      );
    }

    throw Exception(_errorMessage(response, 'Kunde inte hämta fordonsdetalj'));
  }

  static Future<List<HistoryEntryModel>> getVehicleHistory(
    int vehicleId,
    String token, {
    int limit = 100,
    String? search,
  }) async {
    final query = <String, String>{'limit': '$limit'};
    if (search != null && search.trim().isNotEmpty) {
      query['search'] = search.trim();
    }

    final response = await http.get(
      Uri.parse(
        '$baseUrl/vehicles/$vehicleId/history',
      ).replace(queryParameters: query),
      headers: authHeaders(token),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as List<dynamic>;
      return data
          .map(
            (item) => HistoryEntryModel.fromJson(item as Map<String, dynamic>),
          )
          .toList();
    }

    throw Exception(_errorMessage(response, 'Kunde inte hämta historik'));
  }

  static Future<List<HistoryEntryModel>> getCompanyHistory(
    String token, {
    String? search,
    int? vehicleId,
    String? registrationNumber,
    int limit = 150,
  }) async {
    final query = <String, String>{'limit': '$limit'};
    if (search != null && search.trim().isNotEmpty) {
      query['search'] = search.trim();
    }
    if (vehicleId != null && vehicleId > 0) query['vehicle_id'] = '$vehicleId';
    if (registrationNumber != null && registrationNumber.trim().isNotEmpty) {
      query['registration_number'] = registrationNumber.trim();
    }

    final uri = Uri.parse('$baseUrl/history').replace(queryParameters: query);
    final response = await http.get(uri, headers: authHeaders(token));

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as List<dynamic>;
      return data
          .map(
            (item) => HistoryEntryModel.fromJson(item as Map<String, dynamic>),
          )
          .toList();
    }

    throw Exception(_errorMessage(response, 'Kunde inte hämta historik'));
  }

  static Future<void> deleteHistoryEntry(String token, int historyId) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/history/$historyId'),
      headers: authHeaders(token),
    );

    if (response.statusCode == 200 || response.statusCode == 204) {
      return;
    }

    throw Exception(_errorMessage(response, 'Kunde inte ta bort historikpost'));
  }

  static Future<Map<String, dynamic>> importVehiclesSpreadsheet(
    String token,
    List<int> bytes,
    String filename, {
    bool dryRun = false,
  }) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse(
        '$baseUrl/vehicles/import',
      ).replace(queryParameters: dryRun ? {'dry_run': 'true'} : null),
    );
    request.headers['Authorization'] = 'Bearer $token';
    request.files.add(
      http.MultipartFile.fromBytes('file', bytes, filename: filename),
    );

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }

    throw Exception(_errorMessage(response, 'Kunde inte importera fordonsfil'));
  }

  static Future<Map<String, dynamic>> createVehicle(
    String token, {
    required String registrationNumber,
    required String brand,
    required String model,
    required String type,
    required int kilometer,
    int? operatingHours,
    int? year,
    String? vehicleId,
    String? vin,
    String? notes,
    String? axle1Serial,
    String? axle2Serial,
    String? axle3Serial,
    String? axle4Serial,
    String? axle5Serial,
    String status = 'ok',
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/vehicles'),
      headers: authHeaders(token),
      body: jsonEncode({
        'vehicle_id': vehicleId,
        'registration_number': registrationNumber,
        'brand': brand,
        'model': model,
        'year': year,
        'type': type,
        'kilometer': kilometer,
        'operating_hours': operatingHours,
        'vin': vin,
        'notes': notes,
        'axle_1_serial': axle1Serial,
        'axle_2_serial': axle2Serial,
        'axle_3_serial': axle3Serial,
        'axle_4_serial': axle4Serial,
        'axle_5_serial': axle5Serial,
        'status': status,
      }),
    );

    if (response.statusCode == 201 || response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }

    throw Exception(_errorMessage(response, 'Kunde inte skapa fordon'));
  }

  static Future<Map<String, dynamic>> updateVehicle(
    String token,
    int vehicleId, {
    String? registrationNumber,
    String? brand,
    String? model,
    String? type,
    int? kilometer,
    int? operatingHours,
    int? year,
    String? internalVehicleId,
    String? vin,
    String? notes,
    String? axle1Serial,
    String? axle2Serial,
    String? axle3Serial,
    String? axle4Serial,
    String? axle5Serial,
    String? status,
  }) async {
    final response = await http.patch(
      Uri.parse('$baseUrl/vehicles/$vehicleId'),
      headers: authHeaders(token),
      body: jsonEncode({
        'vehicle_id': internalVehicleId,
        'registration_number': registrationNumber,
        'brand': brand,
        'model': model,
        'year': year,
        'type': type,
        'kilometer': kilometer,
        'operating_hours': operatingHours,
        'vin': vin,
        'notes': notes,
        'axle_1_serial': axle1Serial,
        'axle_2_serial': axle2Serial,
        'axle_3_serial': axle3Serial,
        'axle_4_serial': axle4Serial,
        'axle_5_serial': axle5Serial,
        'status': status,
      }),
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }

    throw Exception(_errorMessage(response, 'Kunde inte uppdatera fordon'));
  }

  static Future<void> archiveVehicle(String token, int vehicleId) async {
    final response = await http.patch(
      Uri.parse('$baseUrl/vehicles/$vehicleId/archive'),
      headers: authHeaders(token),
    );

    if (response.statusCode == 200) {
      return;
    }

    throw Exception(_errorMessage(response, 'Kunde inte arkivera fordon'));
  }

  static Future<void> unarchiveVehicle(String token, int vehicleId) async {
    final response = await http.patch(
      Uri.parse('$baseUrl/vehicles/$vehicleId/unarchive'),
      headers: authHeaders(token),
    );

    if (response.statusCode == 200) {
      return;
    }

    throw Exception(_errorMessage(response, 'Kunde inte återställa fordon'));
  }

  static Future<void> deleteVehicle(String token, int vehicleId) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/vehicles/$vehicleId'),
      headers: authHeaders(token),
    );

    if (response.statusCode == 200) {
      return;
    }

    throw Exception(_errorMessage(response, 'Kunde inte ta bort fordon'));
  }

  static Future<Map<String, dynamic>> reportIssue(
    int vehicleId,
    String category,
    String description,
    String token,
  ) async {
    final response = await http.post(
      Uri.parse('$baseUrl/reports'),
      headers: authHeaders(token),
      body: jsonEncode({
        'vehicle_id': vehicleId,
        'category': category,
        'description': description,
      }),
    );

    if (response.statusCode == 201 || response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }

    throw Exception(_errorMessage(response, 'Kunde inte skapa felrapport'));
  }

  static Future<void> uploadReportImage(
    int reportId,
    List<int> bytes,
    String filename,
    String token,
  ) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/reports/$reportId/images'),
    );

    request.headers['Authorization'] = 'Bearer $token';

    request.files.add(
      http.MultipartFile.fromBytes('image', bytes, filename: filename),
    );

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode != 201 && response.statusCode != 200) {
      throw Exception(_errorMessage(response, 'Kunde inte ladda upp bild'));
    }
  }

  static Future<List<ReportModel>> getMyReports(String token) async {
    final response = await http.get(
      Uri.parse('$baseUrl/reports/my'),
      headers: authHeaders(token),
    );

    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(response.body) as List<dynamic>;
      return data
          .map((item) => ReportModel.fromJson(item as Map<String, dynamic>))
          .toList();
    }

    throw Exception(_errorMessage(response, 'Kunde inte hämta rapporter'));
  }

  static Future<ReportModel> getReportDetail(int reportId, String token) async {
    final response = await http.get(
      Uri.parse('$baseUrl/reports/$reportId'),
      headers: authHeaders(token),
    );

    if (response.statusCode == 200) {
      return ReportModel.fromJson(
        jsonDecode(response.body) as Map<String, dynamic>,
      );
    }

    throw Exception(_errorMessage(response, 'Kunde inte hämta rapportdetalj'));
  }

  static Future<ReportModel> updateReport(
    int reportId,
    String token, {
    required String category,
    required String description,
  }) async {
    final response = await http.patch(
      Uri.parse('$baseUrl/reports/$reportId'),
      headers: authHeaders(token),
      body: jsonEncode({'category': category, 'description': description}),
    );

    if (response.statusCode == 200) {
      return ReportModel.fromJson(
        jsonDecode(response.body) as Map<String, dynamic>,
      );
    }

    throw Exception(_errorMessage(response, 'Kunde inte uppdatera rapport'));
  }

  static Future<ReportModel> updateReportStatus(
    int reportId,
    String token, {
    required String status,
    int? assignedToUserId,
    String? fixDescription,
    bool clearAssignment = false,
  }) async {
    final response = await http.patch(
      Uri.parse('$baseUrl/reports/$reportId/status'),
      headers: authHeaders(token),
      body: jsonEncode({
        'status': status,
        'assigned_to_user_id': clearAssignment ? null : assignedToUserId,
        'fix_description': fixDescription,
        'clear_assignment': clearAssignment,
      }),
    );

    if (response.statusCode == 200) {
      return ReportModel.fromJson(
        jsonDecode(response.body) as Map<String, dynamic>,
      );
    }

    throw Exception(
      _errorMessage(response, 'Kunde inte uppdatera rapportstatus'),
    );
  }

  static Future<void> deleteReport(String token, int reportId) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/reports/$reportId'),
      headers: authHeaders(token),
    );

    if (response.statusCode == 200 || response.statusCode == 204) {
      return;
    }

    throw Exception(_errorMessage(response, 'Kunde inte ta bort rapport'));
  }

  static Future<List<AssignableUser>> getAssignableWorkshopUsers(
    String token,
  ) async {
    final response = await http.get(
      Uri.parse('$baseUrl/users/assignable'),
      headers: authHeaders(token),
    );

    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(response.body) as List<dynamic>;
      return data
          .map((item) => AssignableUser.fromJson(item as Map<String, dynamic>))
          .toList();
    }

    throw Exception(
      _errorMessage(response, 'Kunde inte hämta ansvariga användare'),
    );
  }

  static Future<List<ServiceItem>> getServices(
    String token, {
    int? vehicleId,
    String? status,
  }) async {
    final query = <String, String>{};
    if (vehicleId != null) query['vehicle_id'] = vehicleId.toString();
    if (status != null && status.isNotEmpty) query['status'] = status;

    final uri = Uri.parse('$baseUrl/services').replace(queryParameters: query);
    final response = await http.get(uri, headers: authHeaders(token));

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as List<dynamic>;
      return data
          .map((item) => ServiceItem.fromJson(item as Map<String, dynamic>))
          .toList();
    }

    throw Exception(_errorMessage(response, 'Kunde inte hämta service'));
  }

  static Future<ServiceItem> createService(
    String token, {
    required int vehicleId,
    required String title,
    required String type,
    required String triggerType,
    String? date,
    int? dueKilometer,
    int? dueOperatingHours,
    String? comment,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/services'),
      headers: authHeaders(token),
      body: jsonEncode({
        'vehicle_id': vehicleId,
        'title': title,
        'type': type,
        'trigger_type': triggerType,
        'date': date,
        'due_kilometer': dueKilometer,
        'due_operating_hours': dueOperatingHours,
        'comment': comment,
      }),
    );

    if (response.statusCode == 201 || response.statusCode == 200) {
      return ServiceItem.fromJson(
        jsonDecode(response.body) as Map<String, dynamic>,
      );
    }

    throw Exception(_errorMessage(response, 'Kunde inte skapa service'));
  }

  static Future<ServiceItem> updateService(
    String token,
    int serviceId, {
    String? status,
    String? comment,
    String? completedComment,
    String? title,
    String? type,
    String? triggerType,
    String? date,
    int? dueKilometer,
    int? dueOperatingHours,
  }) async {
    final body = <String, dynamic>{};
    if (status != null) body['status'] = status;
    if (comment != null) body['comment'] = comment;
    if (completedComment != null) body['completed_comment'] = completedComment;
    if (title != null) body['title'] = title;
    if (type != null) body['type'] = type;
    if (triggerType != null) body['trigger_type'] = triggerType;
    if (date != null) body['date'] = date;
    if (dueKilometer != null) body['due_kilometer'] = dueKilometer;
    if (dueOperatingHours != null) {
      body['due_operating_hours'] = dueOperatingHours;
    }

    final response = await http.patch(
      Uri.parse('$baseUrl/services/$serviceId'),
      headers: authHeaders(token),
      body: jsonEncode(body),
    );

    if (response.statusCode == 200) {
      return ServiceItem.fromJson(
        jsonDecode(response.body) as Map<String, dynamic>,
      );
    }

    throw Exception(_errorMessage(response, 'Kunde inte uppdatera service'));
  }

  static Future<void> deleteService(String token, int serviceId) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/services/$serviceId'),
      headers: authHeaders(token),
    );

    if (response.statusCode == 200 || response.statusCode == 204) {
      return;
    }

    throw Exception(_errorMessage(response, 'Kunde inte ta bort service'));
  }

  static Future<Map<String, dynamic>> getMe(String token) async {
    final response = await http.get(
      Uri.parse('$baseUrl/auth/me'),
      headers: authHeaders(token),
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }

    throw Exception(_errorMessage(response, 'Kunde inte hämta användare'));
  }

  static Future<AppUser> getCurrentUser(String token) async {
    final response = await getMe(token);
    return AppUser.fromMeResponse(response);
  }

  static Future<List<UserSummaryModel>> getUsers(String token) async {
    final response = await http.get(
      Uri.parse('$baseUrl/users'),
      headers: authHeaders(token),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as List<dynamic>;
      return data
          .map(
            (item) => UserSummaryModel.fromJson(item as Map<String, dynamic>),
          )
          .toList();
    }

    throw Exception(_errorMessage(response, 'Kunde inte hämta användare'));
  }

  static Future<Map<String, dynamic>> importUsersSpreadsheet(
    String token,
    List<int> bytes,
    String filename,
  ) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/users/import'),
    );
    request.headers['Authorization'] = 'Bearer $token';
    request.files.add(
      http.MultipartFile.fromBytes('file', bytes, filename: filename),
    );

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }

    throw Exception(
      _errorMessage(response, 'Kunde inte importera användarfil'),
    );
  }

  static Future<UserSummaryModel> createUser(
    String token, {
    required String name,
    required String email,
    required String password,
    required String role,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/users'),
      headers: authHeaders(token),
      body: jsonEncode({
        'name': name,
        'email': email,
        'password': password,
        'role': role,
      }),
    );

    if (response.statusCode == 201 || response.statusCode == 200) {
      return UserSummaryModel.fromJson(
        jsonDecode(response.body) as Map<String, dynamic>,
      );
    }

    throw Exception(_errorMessage(response, 'Kunde inte skapa användare'));
  }

  static Future<UserSummaryModel> updateUser(
    String token,
    int userId, {
    required String name,
    required String email,
    required String role,
    String? password,
  }) async {
    final response = await http.patch(
      Uri.parse('$baseUrl/users/$userId'),
      headers: authHeaders(token),
      body: jsonEncode({
        'name': name,
        'email': email,
        'role': role,
        'password': password,
      }),
    );

    if (response.statusCode == 200) {
      return UserSummaryModel.fromJson(
        jsonDecode(response.body) as Map<String, dynamic>,
      );
    }

    throw Exception(_errorMessage(response, 'Kunde inte uppdatera användare'));
  }

  static Future<void> deleteUser(String token, int userId) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/users/$userId'),
      headers: authHeaders(token),
    );

    if (response.statusCode == 200) {
      return;
    }

    throw Exception(_errorMessage(response, 'Kunde inte ta bort användare'));
  }

  static Future<List<NotificationModel>> getNotifications(String token) async {
    final response = await http.get(
      Uri.parse('$baseUrl/notifications'),
      headers: authHeaders(token),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as List<dynamic>;
      return data
          .map(
            (item) => NotificationModel.fromJson(item as Map<String, dynamic>),
          )
          .toList();
    }

    throw Exception(_errorMessage(response, 'Kunde inte hämta notiser'));
  }

  static Future<NotificationModel> markNotificationRead(
    String token,
    int notificationId,
  ) async {
    final response = await http.patch(
      Uri.parse('$baseUrl/notifications/$notificationId/read'),
      headers: authHeaders(token),
    );

    if (response.statusCode == 200) {
      return NotificationModel.fromJson(
        jsonDecode(response.body) as Map<String, dynamic>,
      );
    }

    throw Exception(
      _errorMessage(response, 'Kunde inte markera notis som läst'),
    );
  }

  static String imageUrl(String path) {
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return path;
    }

    if (path.startsWith('/uploads/')) {
      return '$_normalizedServerUrl$path';
    }

    return '$_normalizedServerUrl$path';
  }

  static Future<List<ReportModel>> getWorkshopReports(String token) async {
    final response = await http.get(
      Uri.parse('$baseUrl/reports'),
      headers: authHeaders(token),
    );

    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(response.body) as List<dynamic>;
      return data
          .map((item) => ReportModel.fromJson(item as Map<String, dynamic>))
          .toList();
    }

    throw Exception(_errorMessage(response, 'Kunde inte hämta verkstadstavla'));
  }
}
