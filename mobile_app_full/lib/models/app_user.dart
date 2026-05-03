class AppUser {
  final int id;
  final int companyId;
  final String companyName;
  final String name;
  final String email;
  final String role;
  final Map<String, dynamic> permissions;

  const AppUser({
    required this.id,
    required this.companyId,
    required this.companyName,
    required this.name,
    required this.email,
    required this.role,
    required this.permissions,
  });

  factory AppUser.fromJson(Map<String, dynamic> json) {
    final permissions = json['permissions'] is Map<String, dynamic>
        ? Map<String, dynamic>.from(json['permissions'] as Map<String, dynamic>)
        : <String, dynamic>{};

    return AppUser(
      id: _parseInt(json['id']),
      companyId: _parseInt(json['company_id']),
      companyName: _readString(
        json['company_name'] ?? json['company'] ?? json['organization'],
        fallback: 'ROCAB',
      ),
      name: _readString(json['name'], fallback: 'Användare'),
      email: _readString(json['email']),
      role: _readString(json['role']),
      permissions: permissions,
    );
  }

  factory AppUser.fromMeResponse(Map<String, dynamic> response) {
    final rawUser = response['user'];
    if (rawUser is Map<String, dynamic>) {
      return AppUser.fromJson(rawUser);
    }
    return AppUser.fromJson(response);
  }

  bool get canAccessWorkshopBoard => _permission('canAccessWorkshopBoard');
  bool get canManageUsers => _permission('canManageUsers');
  bool get canManageVehicles => _permission('canManageVehicles');
  bool get canPlanService => _permission('canPlanService');
  bool get canViewVehicleHistory => _permission('canViewVehicleHistory');
  bool get canUpdateReportStatus => _permission('canUpdateReportStatus');
  bool get canCreateReports => _permission('canCreateReports');
  bool get canUploadReportImages => _permission('canUploadReportImages');

  bool _permission(String key) {
    final value = permissions[key];
    if (value is bool) return value;
    if (value is String) return value.toLowerCase() == 'true';
    return false;
  }

  static int _parseInt(dynamic value) {
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static String _readString(dynamic value, {String fallback = ''}) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? fallback : text;
  }
}
