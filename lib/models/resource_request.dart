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
  });

  final int id;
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

  factory ResourceRequest.fromJson(Map<String, dynamic> json) {
    final location = json['location'] as Map<String, dynamic>;
    return ResourceRequest(
      id: json['id'] as int,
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
    );
  }
}
