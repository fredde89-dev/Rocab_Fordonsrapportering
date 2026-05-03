class UserSummaryModel {
  final int id;
  final String name;
  final String email;
  final String role;
  final String createdAt;

  const UserSummaryModel({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.createdAt,
  });

  factory UserSummaryModel.fromJson(Map<String, dynamic> json) {
    return UserSummaryModel(
      id: _readInt(json['id']),
      name: _readString(json['name'], fallback: 'Användare'),
      email: _readString(json['email']),
      role: _readString(json['role']),
      createdAt: _readString(json['created_at']),
    );
  }

  static int _readInt(dynamic value) {
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static String _readString(dynamic value, {String fallback = ''}) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty || text.toLowerCase() == 'null' ? fallback : text;
  }
}
