class RequestLocation {
  const RequestLocation({
    required this.label,
    required this.area,
    required this.latitude,
    required this.longitude,
    this.attribution,
  });

  final String label;
  final String area;
  final double latitude;
  final double longitude;
  final String? attribution;

  factory RequestLocation.fromJson(Map<String, dynamic> json) =>
      RequestLocation(
        label: json['label'] as String,
        area: json['area'] as String,
        latitude: (json['latitude'] as num).toDouble(),
        longitude: (json['longitude'] as num).toDouble(),
        attribution: json['attribution'] as String?,
      );

  Map<String, dynamic> toJson() => {
    'label': label,
    'area': area,
    'latitude': latitude,
    'longitude': longitude,
  };
}
