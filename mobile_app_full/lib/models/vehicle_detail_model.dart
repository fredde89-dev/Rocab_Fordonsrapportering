import 'history_entry_model.dart';
import 'report_model.dart';
import 'service_item.dart';

class VehicleDetailModel {
  final int id;
  final String vehicleId;
  final String registrationNumber;
  final String brand;
  final String model;
  final String type;
  final int year;
  final int kilometer;
  final int operatingHours;
  final String vin;
  final String notes;
  final String axle1Serial;
  final String axle2Serial;
  final String axle3Serial;
  final String axle4Serial;
  final String axle5Serial;
  final String status;
  final String createdAt;
  final String updatedAt;
  final int openReportsCount;
  final int plannedServicesCount;
  final int overdueServicesCount;
  final List<ReportModel> activeReports;
  final List<ServiceItem> plannedServices;
  final List<ServiceItem> recentServices;
  final List<HistoryEntryModel> history;

  const VehicleDetailModel({
    required this.id,
    required this.vehicleId,
    required this.registrationNumber,
    required this.brand,
    required this.model,
    required this.type,
    required this.year,
    required this.kilometer,
    required this.operatingHours,
    required this.vin,
    required this.notes,
    required this.axle1Serial,
    required this.axle2Serial,
    required this.axle3Serial,
    required this.axle4Serial,
    required this.axle5Serial,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    required this.openReportsCount,
    required this.plannedServicesCount,
    required this.overdueServicesCount,
    required this.activeReports,
    required this.plannedServices,
    required this.recentServices,
    required this.history,
  });

  factory VehicleDetailModel.fromJson(Map<String, dynamic> json) {
    return VehicleDetailModel(
      id: _readInt(json['id']),
      vehicleId: _readString(json['vehicle_id']),
      registrationNumber: _readString(json['registration_number']),
      brand: _readString(json['brand']),
      model: _readString(json['model']),
      type: _readString(json['type']),
      year: _readInt(json['year']),
      kilometer: _readInt(json['kilometer']),
      operatingHours: _readInt(json['operating_hours']),
      vin: _readString(json['vin']),
      notes: _readString(json['notes']),
      axle1Serial: _readString(json['axle_1_serial']),
      axle2Serial: _readString(json['axle_2_serial']),
      axle3Serial: _readString(json['axle_3_serial']),
      axle4Serial: _readString(json['axle_4_serial']),
      axle5Serial: _readString(json['axle_5_serial']),
      status: _readString(json['status'], fallback: 'ok'),
      createdAt: _readString(json['created_at']),
      updatedAt: _readString(json['updated_at']),
      openReportsCount: _readInt(json['open_reports_count']),
      plannedServicesCount: _readInt(json['planned_services_count']),
      overdueServicesCount: _readInt(json['overdue_services_count']),
      activeReports: _readReportList(json['active_reports']),
      plannedServices: _readServiceList(json['service_bookings']),
      recentServices: _readServiceList(json['recent_services']),
      history: _readHistoryList(json['history']),
    );
  }

  String get displayName => [registrationNumber, brand, model]
      .where((part) => part.isNotEmpty)
      .join(' ');

  List<String> get axleSerials => [axle1Serial, axle2Serial, axle3Serial, axle4Serial, axle5Serial]
      .where((part) => part.isNotEmpty)
      .toList();

  static int _readInt(dynamic value) {
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static String _readString(dynamic value, {String fallback = ''}) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty || text.toLowerCase() == 'null' ? fallback : text;
  }

  static List<ReportModel> _readReportList(dynamic value) {
    if (value is! List) return const [];
    return value
        .whereType<Map>()
        .map((item) => ReportModel.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  static List<ServiceItem> _readServiceList(dynamic value) {
    if (value is! List) return const [];
    return value
        .whereType<Map>()
        .map((item) => ServiceItem.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  static List<HistoryEntryModel> _readHistoryList(dynamic value) {
    if (value is! List) return const [];
    return value
        .whereType<Map>()
        .map((item) => HistoryEntryModel.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }
}
