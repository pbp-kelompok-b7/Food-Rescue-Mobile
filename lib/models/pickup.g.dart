// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'pickup.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Pickup _$PickupFromJson(Map<String, dynamic> json) => Pickup(
  id: (json['id'] as num?)?.toInt(),
  createdAt: json['created_at'] == null
      ? null
      : DateTime.parse(json['created_at'] as String),
  updatedAt: json['updated_at'] == null
      ? null
      : DateTime.parse(json['updated_at'] as String),
  version: (json['version'] as num?)?.toInt(),
  reservationId: (json['reservation_id'] as num).toInt(),
  scheduledAt: DateTime.parse(json['scheduled_at'] as String),
  location: json['location'] as Map<String, dynamic>? ?? {},
  instructions: json['instructions'] as String?,
  status:
      $enumDecodeNullable(_$PickupStatusEnumMap, json['status']) ??
      PickupStatus.scheduled,
  completedAt: json['completed_at'] == null
      ? null
      : DateTime.parse(json['completed_at'] as String),
  noShowAt: json['no_show_at'] == null
      ? null
      : DateTime.parse(json['no_show_at'] as String),
  cancelledAt: json['cancelled_at'] == null
      ? null
      : DateTime.parse(json['cancelled_at'] as String),
);

Map<String, dynamic> _$PickupToJson(Pickup instance) => <String, dynamic>{
  'id': instance.id,
  'created_at': instance.createdAt?.toIso8601String(),
  'updated_at': instance.updatedAt?.toIso8601String(),
  'version': instance.version,
  'reservation_id': instance.reservationId,
  'scheduled_at': instance.scheduledAt.toIso8601String(),
  'location': instance.location,
  'instructions': instance.instructions,
  'status': _$PickupStatusEnumMap[instance.status]!,
  'completed_at': instance.completedAt?.toIso8601String(),
  'no_show_at': instance.noShowAt?.toIso8601String(),
  'cancelled_at': instance.cancelledAt?.toIso8601String(),
};

const _$PickupStatusEnumMap = {
  PickupStatus.scheduled: 'SCHEDULED',
  PickupStatus.completed: 'COMPLETED',
  PickupStatus.noShow: 'NO_SHOW',
  PickupStatus.cancelled: 'CANCELLED',
};
