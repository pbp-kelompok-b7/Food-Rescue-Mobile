import 'package:json_annotation/json_annotation.dart';

part 'pickup.g.dart';

@JsonEnum(valueField: 'apiValue')
enum PickupStatus {
  scheduled('SCHEDULED'),
  completed('COMPLETED'),
  noShow('NO_SHOW'),
  cancelled('CANCELLED');

  const PickupStatus(this.apiValue);

  final String apiValue;
}

/// Pickup record from the Food Rescue API.
@JsonSerializable(fieldRename: FieldRename.snake)
class Pickup {
  const Pickup({
    required this.reservationId,
    required this.scheduledAt,
    this.location = const {},
    this.instructions,
    this.status = PickupStatus.scheduled,
    this.completedAt,
    this.noShowAt,
    this.cancelledAt,
    this.id,
  });

  factory Pickup.fromJson(Map<String, dynamic> json) =>
      _$PickupFromJson(json);

  @JsonKey(includeToJson: false)
  final int? id;

  @JsonKey(name: 'reservation')
  final int reservationId;

  final DateTime scheduledAt;

  @JsonKey(defaultValue: <String, dynamic>{})
  final Map<String, dynamic> location;

  final String? instructions;

  @JsonKey(defaultValue: PickupStatus.scheduled)
  final PickupStatus status;

  final DateTime? completedAt;
  final DateTime? noShowAt;
  final DateTime? cancelledAt;

  Map<String, dynamic> toJson() => _$PickupToJson(this);
}
