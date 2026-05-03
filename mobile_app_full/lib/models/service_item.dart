class ServiceItem {
  final int id;
  final int vehicleId;
  final String vehicle;
  final String registrationNumber;
  final String title;
  final String type;
  final String triggerType;
  final String status;
  final String date;
  final int dueKilometer;
  final int dueOperatingHours;
  final String comment;
  final String completedComment;
  final String createdByName;
  final String completedByName;
  final String completedAt;
  final String createdAt;
  final String updatedAt;

  const ServiceItem({
    required this.id,
    required this.vehicleId,
    required this.vehicle,
    required this.registrationNumber,
    required this.title,
    required this.type,
    required this.triggerType,
    required this.status,
    required this.date,
    required this.dueKilometer,
    required this.dueOperatingHours,
    required this.comment,
    required this.completedComment,
    required this.createdByName,
    required this.completedByName,
    required this.completedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  factory ServiceItem.fromJson(Map<String, dynamic> json) {
    final registrationNumber = _readString(json['registration_number']);
    final brand = _readString(json['brand']);
    final model = _readString(json['model']);
    final directVehicle = _readString(json['vehicle']);

    return ServiceItem(
      id: _readInt(json['id']),
      vehicleId: _readInt(json['vehicle_id']),
      vehicle: directVehicle.isNotEmpty
          ? directVehicle
          : [registrationNumber, brand, model]
                .where((part) => part.isNotEmpty)
                .join(' '),
      registrationNumber: registrationNumber,
      title: _readString(json['title']),
      type: _readString(json['type'], fallback: 'service'),
      triggerType: _readString(json['trigger_type'], fallback: 'date'),
      status: _readString(json['status'], fallback: 'planned'),
      date: _readString(json['date']),
      dueKilometer: _readInt(json['due_kilometer']),
      dueOperatingHours: _readInt(json['due_operating_hours']),
      comment: _readString(json['comment']),
      completedComment: _readString(json['completed_comment']),
      createdByName: _readString(json['created_by_name']),
      completedByName: _readString(json['completed_by_name']),
      completedAt: _readString(json['completed_at']),
      createdAt: _readString(json['created_at']),
      updatedAt: _readString(json['updated_at']),
    );
  }

  bool get isPlanned => status == 'planned';
  bool get isDone => status == 'done';
  bool get isCancelled => status == 'cancelled';

  static int _readInt(dynamic value) {
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static String _readString(dynamic value, {String fallback = ''}) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty || text.toLowerCase() == 'null' ? fallback : text;
  }
}
