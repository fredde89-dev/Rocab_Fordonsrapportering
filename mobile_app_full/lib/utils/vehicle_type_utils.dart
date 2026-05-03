import 'package:flutter/material.dart';

const Map<String, int> vehicleTypeOrder = {
  'lastbil': 0,
  'släp': 1,
  'maskin': 2,
  'personbil': 3,
  'lastväxlarflak': 4,
  'redskap': 5,
};

const Map<String, String> vehicleTypeSingleLabels = {
  'alla': 'Alla',
  'lastbil': 'Lastbil',
  'släp': 'Släp',
  'maskin': 'Maskin',
  'lastväxlarflak': 'Flak',
  'personbil': 'Personbil',
  'redskap': 'Redskap',
};

const Map<String, String> vehicleTypePluralLabels = {
  'alla': 'Alla fordon',
  'lastbil': 'Lastbilar',
  'släp': 'Släp',
  'maskin': 'Maskiner',
  'lastväxlarflak': 'Flak',
  'personbil': 'Personbilar',
  'redskap': 'Redskap',
};

String normalizeVehicleType(dynamic value) {
  final text = value?.toString().trim().toLowerCase() ?? '';
  switch (text) {
    case 'slap':
      return 'släp';
    case 'flak':
      return 'lastväxlarflak';
    default:
      return text;
  }
}

String vehicleTypeLabel(String type, {bool plural = false}) {
  final normalized = normalizeVehicleType(type);
  final labels = plural ? vehicleTypePluralLabels : vehicleTypeSingleLabels;
  return labels[normalized] ?? (normalized.isEmpty ? 'Okänd typ' : normalized);
}

IconData vehicleTypeIcon(String type) {
  switch (normalizeVehicleType(type)) {
    case 'maskin':
      return Icons.precision_manufacturing_outlined;
    case 'släp':
      return Icons.rv_hookup_outlined;
    case 'lastväxlarflak':
      return Icons.move_to_inbox_outlined;
    case 'personbil':
      return Icons.directions_car_outlined;
    case 'redskap':
      return Icons.handyman_outlined;
    default:
      return Icons.local_shipping_outlined;
  }
}

int vehicleTypeSortValue(String type) {
  final normalized = normalizeVehicleType(type);
  return vehicleTypeOrder[normalized] ?? 99;
}

List<String> sortVehicleTypes(Iterable<String> types) {
  final normalized = types
      .map(normalizeVehicleType)
      .where((type) => type.isNotEmpty)
      .toSet()
      .toList();

  normalized.sort((a, b) {
    final orderCompare = vehicleTypeSortValue(a).compareTo(vehicleTypeSortValue(b));
    if (orderCompare != 0) return orderCompare;
    return vehicleTypeLabel(a, plural: true).compareTo(vehicleTypeLabel(b, plural: true));
  });

  return normalized;
}
