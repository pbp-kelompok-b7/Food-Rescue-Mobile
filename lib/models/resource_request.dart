class ResourceRequest {
  const ResourceRequest({
    required this.id,
    required this.category,
    required this.quantityRemaining,
    required this.unit,
    required this.area,
    required this.validUntil,
  });

  final int id;
  final String category;
  final String quantityRemaining;
  final String unit;
  final String area;
  final DateTime validUntil;

  factory ResourceRequest.fromJson(Map<String, dynamic> json) {
    final location = json['location'] as Map<String, dynamic>;
    return ResourceRequest(
      id: json['id'] as int,
      category: json['category'] as String,
      quantityRemaining: json['quantity_remaining'] as String,
      unit: json['unit'] as String,
      area: location['area'] as String,
      validUntil: DateTime.parse(json['valid_until'] as String),
    );
  }
}
