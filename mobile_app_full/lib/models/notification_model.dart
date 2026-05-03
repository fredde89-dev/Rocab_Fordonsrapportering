class NotificationModel {
  final int id;
  final String title;
  final String message;
  final String type;
  final bool readStatus;
  final int relatedReportId;
  final int relatedVehicleId;
  final String createdAt;

  const NotificationModel({
    required this.id,
    required this.title,
    required this.message,
    required this.type,
    required this.readStatus,
    required this.relatedReportId,
    required this.relatedVehicleId,
    required this.createdAt,
  });

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    return NotificationModel(
      id: _readInt(json['id']),
      title: _readString(json['title']),
      message: _readString(json['message']),
      type: _readString(json['type']),
      readStatus: _readBool(json['read_status']),
      relatedReportId: _readInt(json['related_report_id']),
      relatedVehicleId: _readInt(json['related_vehicle_id']),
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

  static bool _readBool(dynamic value) {
    if (value is bool) return value;
    if (value is String) return value.toLowerCase() == 'true';
    return false;
  }
}
