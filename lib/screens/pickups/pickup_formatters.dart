import '../../models/pickup.dart';

String pickupStatusLabel(PickupStatus status) => switch (status) {
  PickupStatus.scheduled => 'Terjadwal',
  PickupStatus.completed => 'Selesai',
  PickupStatus.noShow => 'Tidak hadir',
  PickupStatus.cancelled => 'Dibatalkan',
};

String pickupLocationLabel(Map<String, dynamic> location) {
  final label = location['label']?.toString();
  final area = location['area']?.toString();
  if (label == null || label.isEmpty) return area ?? 'Lokasi tidak tersedia';
  if (area == null || area.isEmpty) return label;
  return '$label, $area';
}

String pickupDateLabel(DateTime value) {
  final jakarta = value.toUtc().add(const Duration(hours: 7));
  return '${jakarta.day} ${_months[jakarta.month - 1]} ${jakarta.year}';
}

String pickupDateTimeLabel(DateTime value) {
  final jakarta = value.toUtc().add(const Duration(hours: 7));
  return '${pickupDateLabel(value)} pukul '
      '${jakarta.hour.toString().padLeft(2, '0')}.'
      '${jakarta.minute.toString().padLeft(2, '0')} WIB';
}

const _months = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];

