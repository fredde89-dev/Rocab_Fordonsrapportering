class AssignableUser {
  final int id;
  final String name;
  final String email;
  final String role;

  const AssignableUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
  });

  factory AssignableUser.fromJson(Map<String, dynamic> json) {
    return AssignableUser(
      id: _parseInt(json['id']),
      name: _readString(json['name'], fallback: 'Okänd användare'),
      email: _readString(json['email']),
      role: _readString(json['role']),
    );
  }

  String get label {
    final roleLabel = switch (role.toLowerCase()) {
      'arbetsledare' => 'Arbetsledare',
      'verkstad' => 'Verkstad',
      'chaufför' => 'Chaufför',
      _ => role,
    };

    if (email.isEmpty) return '$name • $roleLabel';
    return '$name • $roleLabel';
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
