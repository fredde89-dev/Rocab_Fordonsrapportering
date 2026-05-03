class HistoryEntryModel {
  final int id;
  final int vehicleId;
  final int reportId;
  final int serviceId;
  final String eventType;
  final String title;
  final String description;
  final String performedByName;
  final String performedByRole;
  final String createdAt;
  final String vehicle;
  final String registrationNumber;
  final String brand;
  final String model;
  final String reportCategory;
  final String reportStatus;
  final String serviceTitle;
  final String serviceType;
  final String serviceStatus;

  const HistoryEntryModel({
    required this.id,
    required this.vehicleId,
    required this.reportId,
    required this.serviceId,
    required this.eventType,
    required this.title,
    required this.description,
    required this.performedByName,
    required this.performedByRole,
    required this.createdAt,
    required this.vehicle,
    required this.registrationNumber,
    required this.brand,
    required this.model,
    required this.reportCategory,
    required this.reportStatus,
    required this.serviceTitle,
    required this.serviceType,
    required this.serviceStatus,
  });

  factory HistoryEntryModel.fromJson(Map<String, dynamic> json) {
    return HistoryEntryModel(
      id: _readInt(json['id']),
      vehicleId: _readInt(json['vehicle_id']),
      reportId: _readInt(json['report_id']),
      serviceId: _readInt(json['service_id']),
      eventType: _readString(json['event_type']),
      title: _readString(json['title']),
      description: _readString(json['description']),
      performedByName: _readString(json['performed_by_name']),
      performedByRole: _readString(json['performed_by_role']),
      createdAt: _readString(json['created_at']),
      vehicle: _readString(json['vehicle']),
      registrationNumber: _readString(json['registration_number']),
      brand: _readString(json['brand']),
      model: _readString(json['model']),
      reportCategory: _readString(json['report_category']),
      reportStatus: _readString(json['report_status']),
      serviceTitle: _readString(json['service_title']),
      serviceType: _readString(json['service_type']),
      serviceStatus: _readString(json['service_status']),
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
