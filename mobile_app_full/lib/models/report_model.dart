class ReportImage {
  final int id;
  final String imageUrl;
  final String createdAt;

  const ReportImage({
    required this.id,
    required this.imageUrl,
    required this.createdAt,
  });

  factory ReportImage.fromJson(Map<String, dynamic> json) {
    return ReportImage(
      id: ReportModel._parseInt(json['id']),
      imageUrl: ReportModel._parseString(
        json['image_url'] ?? json['url'] ?? json['path'],
      ),
      createdAt: ReportModel._parseString(json['created_at']),
    );
  }
}

class ReportModel {
  final int id;
  final int vehicleId;
  final int reportedByUserId;
  final int assignedToUserId;
  final String vehicle;
  final String registrationNumber;
  final String brand;
  final String model;
  final String category;
  final String description;
  final String status;
  final String vehicleType;
  final String createdAt;
  final String updatedAt;
  final String fixedAt;
  final String reportedByName;
  final String reportedByRole;
  final String assignedToName;
  final String fixDescription;
  final String? imageUrl;
  final int imageCount;
  final List<ReportImage> images;

  const ReportModel({
    required this.id,
    required this.vehicleId,
    required this.reportedByUserId,
    required this.assignedToUserId,
    required this.vehicle,
    required this.registrationNumber,
    required this.brand,
    required this.model,
    required this.category,
    required this.description,
    required this.status,
    required this.vehicleType,
    required this.createdAt,
    required this.updatedAt,
    required this.fixedAt,
    required this.reportedByName,
    required this.reportedByRole,
    required this.assignedToName,
    required this.fixDescription,
    required this.imageUrl,
    required this.imageCount,
    required this.images,
  });

  factory ReportModel.fromJson(Map<String, dynamic> json) {
    final parsedImages = _parseImages(json['images']);
    final rawImageUrl = _parseNullableString(json['image_url']);
    final effectiveImageUrl = rawImageUrl ??
        (parsedImages.isNotEmpty ? parsedImages.first.imageUrl : null);

    return ReportModel(
      id: _parseInt(json['id']),
      vehicleId: _parseInt(json['vehicle_id']),
      reportedByUserId: _parseInt(json['reported_by_user_id']),
      assignedToUserId: _parseInt(json['assigned_to_user_id']),
      vehicle: _parseVehicle(json),
      registrationNumber: _parseString(json['registration_number']),
      brand: _parseString(json['brand']),
      model: _parseString(json['model']),
      category: _parseString(json['category']),
      description: _parseString(json['description']),
      status: _parseString(json['status'], fallback: 'new'),
      vehicleType: _parseString(json['vehicle_type'] ?? json['type']),
      createdAt: ReportModel._parseString(json['created_at']),
      updatedAt: _parseString(json['updated_at']),
      fixedAt: _parseString(json['fixed_at']),
      reportedByName: _parseString(json['reported_by_name']),
      reportedByRole: _parseString(json['reported_by_role']),
      assignedToName: _parseString(json['assigned_to_name']),
      fixDescription: _parseString(json['fix_description']),
      imageUrl: effectiveImageUrl,
      imageCount: _parseInt(json['image_count']) > 0
          ? _parseInt(json['image_count'])
          : parsedImages.length,
      images: parsedImages,
    );
  }

  bool get hasImage => imageCount > 0 || (imageUrl?.isNotEmpty ?? false);
  bool get hasFixDescription => fixDescription.trim().isNotEmpty;
  bool get isFixed => fixedAt.trim().isNotEmpty || status.toLowerCase() == 'done';

  List<ReportImage> get allImages {
    if (images.isNotEmpty) return images;
    if (imageUrl != null && imageUrl!.isNotEmpty) {
      return [
        ReportImage(
          id: 0,
          imageUrl: imageUrl!,
          createdAt: createdAt,
        ),
      ];
    }
    return const [];
  }

  static int _parseInt(dynamic value) {
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static String _parseString(dynamic value, {String fallback = ''}) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty || text.toLowerCase() == 'null' ? fallback : text;
  }

  static String? _parseNullableString(dynamic value) {
    final text = _parseString(value);
    return text.isEmpty ? null : text;
  }

  static String _parseVehicle(Map<String, dynamic> json) {
    final directVehicle = _parseString(json['vehicle']);
    if (directVehicle.isNotEmpty) return directVehicle;

    final registrationNumber = _parseString(json['registration_number']);
    final brand = _parseString(json['brand']);
    final model = _parseString(json['model']);

    final parts = [registrationNumber, brand, model]
        .where((part) => part.isNotEmpty)
        .toList();

    if (parts.isNotEmpty) {
      return parts.join(' ');
    }

    return '';
  }

  static List<ReportImage> _parseImages(dynamic rawImages) {
    if (rawImages is! List) return const [];

    return rawImages
        .whereType<Map>()
        .map((item) => ReportImage.fromJson(Map<String, dynamic>.from(item)))
        .where((image) => image.imageUrl.trim().isNotEmpty)
        .toList();
  }
}
