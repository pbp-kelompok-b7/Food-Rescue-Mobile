import 'request_amount.dart';
import 'request_location.dart';
import 'user_ref.dart';

class ResourceRequest {
  const ResourceRequest({
    required this.id,
    required this.category,
    required this.intendedUse,
    required this.quantityNeeded,
    required this.quantityRemaining,
    required this.unit,
    required this.area,
    required this.validUntil,
    required this.status,
    required this.donateOnly,
    required this.isArchived,
    this.maxUnitPrice,
    this.resourceType,
    this.location,
    this.quantityAllocated,
    this.quantityFulfilled,
    this.owner,
    this.title,
    this.description,
  });

  final int id;
  final String? title;
  final String? description;
  final String category;
  final String intendedUse;
  final String quantityNeeded;
  final String quantityRemaining;
  final String unit;
  final String area;
  final DateTime validUntil;
  final String status;
  final bool donateOnly;
  final bool isArchived;
  final String? maxUnitPrice;
  final String? resourceType;
  final RequestLocation? location;
  final String? quantityAllocated;
  final String? quantityFulfilled;
  final UserRef? owner;

  bool get acceptsOffers =>
      !isArchived &&
      status == 'OPEN' &&
      validUntil.isAfter(DateTime.now()) &&
      (requestDecimalAmount(quantityRemaining, places: 3) ?? BigInt.zero) >
          BigInt.zero;

  factory ResourceRequest.fromJson(Map<String, dynamic> json) {
    final location = json['location'] as Map<String, dynamic>;
    final owner = json['owner'];
    String? optionalText(Object? value) {
      if (value is! String) return null;
      final text = value.trim();
      return text.isEmpty ? null : text;
    }

    return ResourceRequest(
      id: json['id'] as int,
      title: optionalText(json['title']),
      description: optionalText(json['description']),
      category: json['category'] as String,
      intendedUse: json['intended_use'] as String,
      quantityNeeded: json['quantity_needed'] as String,
      quantityRemaining: json['quantity_remaining'] as String,
      unit: json['unit'] as String,
      area: location['area'] as String,
      validUntil: DateTime.parse(json['valid_until'] as String),
      status: json['status'] as String,
      donateOnly: json['donate_only'] as bool,
      isArchived: json['archived_at'] != null,
      maxUnitPrice: json['max_unit_price'] as String?,
      resourceType: json['resource_type'] as String?,
      quantityAllocated: json['quantity_allocated'] as String?,
      quantityFulfilled: json['quantity_fulfilled'] as String?,
      owner: owner is Map<String, dynamic> ? UserRef.fromJson(owner) : null,
      location:
          location['label'] is String &&
              location['latitude'] is num &&
              location['longitude'] is num
          ? RequestLocation.fromJson(location)
          : null,
    );
  }
}
