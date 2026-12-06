import 'package:flutter/material.dart';

import '../../models/reservation.dart';
import '../../theme/app_spacing.dart';
import 'pickup_formatters.dart';

/// Request body accepted by PickupScheduleSerializer in the backend.
class PickupScheduleSubmission {
  const PickupScheduleSubmission({required this.scheduledAt, required this.instructions});

  final String scheduledAt;
  final String? instructions;

  Map<String, dynamic> toJson() => {
    'scheduled_at': scheduledAt,
    'instructions': instructions,
  };
}

class SchedulePickupPage extends StatefulWidget {
  const SchedulePickupPage({
    super.key,
    required this.reservationId,
    required this.currentUserId,
    required this.providerId,
    required this.receiverId,
    required this.reservationStatus,
    required this.pickupExists,
    required this.contactsReady,
    required this.resourceDeadline,
    required this.location,
  });

  /// Values come from the accepted reservation and its accepted snapshot.
  final int reservationId;
  final int currentUserId;
  final int providerId;
  final int receiverId;
  final ReservationStatus reservationStatus;
  final bool pickupExists;
  final bool contactsReady;
  final DateTime resourceDeadline;
  final Map<String, dynamic> location;

  @override
  State<SchedulePickupPage> createState() => _SchedulePickupPageState();
}

class _SchedulePickupPageState extends State<SchedulePickupPage> {
  late DateTime _date;
  TimeOfDay _time = TimeOfDay.now();
  final _instructions = TextEditingController();
  String? _scheduleError;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final deadline = widget.resourceDeadline;
    _date = tomorrow.isBefore(deadline)
        ? tomorrow
        : DateTime(now.year, now.month, now.day);
    _time = TimeOfDay.fromDateTime(now.add(const Duration(hours: 1)));
  }

  @override
  void dispose() {
    _instructions.dispose();
    super.dispose();
  }

  DateTime get _scheduledAt => DateTime(
    _date.year, _date.month, _date.day, _time.hour, _time.minute,
  );

  String _rfc3339Wib(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}T'
      '${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')}:00+07:00';

  void _submit() {
    final canSchedule = widget.currentUserId == widget.providerId &&
        widget.reservationStatus == ReservationStatus.accepted &&
        !widget.pickupExists && widget.contactsReady &&
        widget.location.isNotEmpty &&
        DateTime.now().isBefore(widget.resourceDeadline);
    if (!canSchedule) return;

    final schedule = _scheduledAt;
    if (!schedule.isAfter(DateTime.now())) {
      setState(() => _scheduleError = 'Jadwal pickup harus berada di masa depan.');
      return;
    }
    if (!DateTime.now().isBefore(widget.resourceDeadline)) {
      setState(() => _scheduleError = 'Batas waktu resource sudah lewat.');
      return;
    }
    if (!schedule.isBefore(widget.resourceDeadline)) {
      setState(() => _scheduleError = 'Jadwal pickup harus sebelum batas waktu resource.');
      return;
    }
    final text = _instructions.text.trim();
    setState(() => _scheduleError = null);
    Navigator.pop(context, PickupScheduleSubmission(
      scheduledAt: _rfc3339Wib(schedule),
      instructions: text.isEmpty ? null : text,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final location = pickupLocationLabel(widget.location);
    final canPickDate = DateTime.now().isBefore(widget.resourceDeadline);
    final isProvider = widget.currentUserId == widget.providerId;
    final isReceiver = widget.currentUserId == widget.receiverId;
    final reservationAccepted = widget.reservationStatus == ReservationStatus.accepted;
    final canSchedule = isProvider && reservationAccepted && !widget.pickupExists &&
        widget.contactsReady && widget.location.isNotEmpty && canPickDate;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Kembali',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Atur pickup'),
      ),
      body: ListView(padding: const EdgeInsets.all(AppSpacing.pageInset), children: [
        Text('Atur pickup', style: Theme.of(context).textTheme.headlineLarge),
        const SizedBox(height: AppSpacing.small),
        Text('RSV-${widget.reservationId.toString().padLeft(3, '0')} · '
            '${isProvider ? 'Anda provider' : isReceiver ? 'Anda receiver' : 'Peserta reservasi'}',
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: colors.onSurfaceVariant)),
        const SizedBox(height: AppSpacing.large),
        if (!isProvider)
          _accessNotice(context, 'Akses khusus provider',
            'Hanya provider pada reservation ini yang dapat menjadwalkan pickup.'),
        if (isProvider && !reservationAccepted)
          _accessNotice(context, 'Reservation belum dapat dijadwalkan',
            'Form hanya tersedia untuk reservation berstatus ACCEPTED.'),
        if (isProvider && reservationAccepted && widget.pickupExists)
          _accessNotice(context, 'Pickup sudah dijadwalkan',
            'Reservation ini sudah memiliki pickup.'),
        if (isProvider && reservationAccepted && !widget.pickupExists && !widget.contactsReady)
          _accessNotice(context, 'Kontak belum lengkap',
            'Nomor WhatsApp provider dan receiver harus tersedia sebelum pickup dijadwalkan.'),
        if (isProvider && reservationAccepted && !widget.pickupExists && widget.location.isEmpty)
          _accessNotice(context, 'Lokasi kesepakatan tidak tersedia',
            'Pickup tidak dapat dijadwalkan tanpa lokasi dari accepted snapshot.'),
        if (isProvider && reservationAccepted && !widget.pickupExists && !canPickDate)
          _accessNotice(context, 'Batas resource sudah lewat',
            'Jadwal pickup tidak dapat dibuat setelah batas resource.'),
        if (canSchedule) Card(child: Padding(
          padding: const EdgeInsets.all(AppSpacing.large),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Catat waktu yang sudah disepakati', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: AppSpacing.medium),
            Text('Jadwal harus berada sebelum batas resource.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant)),
            const SizedBox(height: AppSpacing.large),
            Text('Tanggal pickup', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: AppSpacing.small),
            OutlinedButton.icon(
              onPressed: canPickDate ? () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _date,
                  firstDate: DateTime.now(),
                  lastDate: widget.resourceDeadline,
                );
                if (picked != null) setState(() { _date = picked; _scheduleError = null; });
              } : null,
              icon: const Icon(Icons.calendar_today_outlined),
              label: Align(alignment: Alignment.centerLeft, child: Text(pickupDateLabel(_date))),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50), alignment: Alignment.centerLeft),
            ),
            const SizedBox(height: AppSpacing.large),
            Text('Waktu (WIB)', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: AppSpacing.small),
            OutlinedButton.icon(
              onPressed: () async {
                final picked = await showTimePicker(context: context, initialTime: _time);
                if (picked != null) setState(() { _time = picked; _scheduleError = null; });
              },
              icon: const Icon(Icons.schedule_outlined),
              label: Align(alignment: Alignment.centerLeft, child: Text(
                '${_time.hour.toString().padLeft(2, '0')}.${_time.minute.toString().padLeft(2, '0')}',
              )),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50), alignment: Alignment.centerLeft),
            ),
            const SizedBox(height: AppSpacing.medium),
            Text('Pickup harus sebelum ${pickupDateTimeLabel(widget.resourceDeadline)}.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant)),
            if (_scheduleError != null) ...[
              const SizedBox(height: AppSpacing.small),
              Text(_scheduleError!, style: TextStyle(color: colors.error)),
            ],
            const SizedBox(height: AppSpacing.large),
            Text('Instruksi pickup', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: AppSpacing.small),
            TextField(
              controller: _instructions,
              maxLength: 2000,
              minLines: 4,
              maxLines: 6,
              decoration: const InputDecoration(hintText: 'Instruksi untuk pengambilan resource.'),
            ),
            const SizedBox(height: AppSpacing.small),
            Text('Lokasi mengikuti kesepakatan: $location.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant)),
            const SizedBox(height: AppSpacing.large),
            SizedBox(width: double.infinity, child: FilledButton(
              onPressed: _submit, child: const Text('Simpan jadwal'),
            )),
          ]),
        )),
      ]),
    );
  }

  Widget _accessNotice(BuildContext context, String title, String message) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.large),
    child: Card(color: Theme.of(context).colorScheme.tertiaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.large),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: AppSpacing.small),
          Text(message),
        ]),
      ),
    ),
  );
}
