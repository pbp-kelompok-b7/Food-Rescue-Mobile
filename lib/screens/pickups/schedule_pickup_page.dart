import 'package:flutter/material.dart';

import '../../api/api_client.dart';
import '../../api/api_exception.dart';
import '../../models/pickup.dart';
import '../../models/reservation.dart';
import '../../services/pickup_service.dart';
import '../../services/reservation_service.dart';
import '../../theme/app_spacing.dart';
import '../reservations/reservation_widgets.dart' show MessageView;
import 'pickup_formatters.dart';
import 'pickup_navigation_menu.dart';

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
    this.pickupService,
    this.reservationService,
    this.onNavigate,
    this.onAccount,
    this.onAccountItemSelected,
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
  final PickupService? pickupService;
  final ReservationService? reservationService;
  final ValueChanged<String>? onNavigate;
  final VoidCallback? onAccount;
  final ValueChanged<String>? onAccountItemSelected;

  @override
  State<SchedulePickupPage> createState() => _SchedulePickupPageState();
}

class _SchedulePickupPageState extends State<SchedulePickupPage> {
  late DateTime _date;
  TimeOfDay _time = TimeOfDay.now();
  final _instructions = TextEditingController();
  String? _scheduleError;
  String? _sessionExpiredMessage;
  Future<void> Function()? _retryExpiredAction;
  bool _submitting = false;
  bool _cancelling = false;
  bool _menuOpen = false;

  @override
  void initState() {
    super.initState();
    final now = _nowWib;
    final tomorrow = DateTime.utc(now.year, now.month, now.day + 1);
    final deadline = _deadlineWib;
    _date = tomorrow.isBefore(deadline)
        ? tomorrow
        : DateTime.utc(now.year, now.month, now.day);
    _time = TimeOfDay.fromDateTime(now.add(const Duration(hours: 1)));
  }

  @override
  void dispose() {
    _instructions.dispose();
    super.dispose();
  }

  DateTime get _nowWib => DateTime.now().toUtc().add(const Duration(hours: 7));

  DateTime get _deadlineWib =>
      widget.resourceDeadline.toUtc().add(const Duration(hours: 7));

  DateTime get _scheduledAtWib => DateTime.utc(
    _date.year,
    _date.month,
    _date.day,
    _time.hour,
    _time.minute,
  );

  DateTime get _scheduledAtInstant =>
      _scheduledAtWib.subtract(const Duration(hours: 7));

  String _rfc3339Wib(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}T'
      '${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')}:00+07:00';

  Future<void> _submit() async {
    final canSchedule =
        widget.currentUserId == widget.providerId &&
        widget.reservationStatus == ReservationStatus.accepted &&
        !widget.pickupExists &&
        widget.contactsReady &&
        widget.location.isNotEmpty &&
        DateTime.now().isBefore(widget.resourceDeadline);
    if (!canSchedule) return;

    final schedule = _scheduledAtWib;
    final scheduleInstant = _scheduledAtInstant;
    final now = DateTime.now().toUtc();
    final deadline = widget.resourceDeadline.toUtc();
    if (!scheduleInstant.isAfter(now)) {
      setState(
        () => _scheduleError = 'Jadwal pickup harus berada di masa depan.',
      );
      return;
    }
    if (!now.isBefore(deadline)) {
      setState(() => _scheduleError = 'Batas waktu resource sudah lewat.');
      return;
    }
    if (!scheduleInstant.isBefore(deadline)) {
      setState(
        () => _scheduleError =
            'Jadwal pickup harus sebelum batas waktu resource.',
      );
      return;
    }
    final text = _instructions.text.trim();
    setState(() {
      _scheduleError = null;
      _submitting = true;
    });
    try {
      final pickup = await (widget.pickupService ?? PickupService()).schedule(
        reservationId: widget.reservationId,
        scheduledAt: DateTime.parse(_rfc3339Wib(schedule)),
        instructions: text.isEmpty ? null : text,
      );
      if (mounted) Navigator.pop<Pickup>(context, pickup);
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          if (error.isUnauthenticated) {
            _sessionExpiredMessage = error.displayMessage;
            _retryExpiredAction = _submit;
          } else {
            _scheduleError = error.displayMessage;
          }
        });
      }
    } on FormatException catch (error) {
      if (mounted) setState(() => _scheduleError = error.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _cancelReservation() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Batalkan reservasi?'),
        content: const Text('Kesepakatan reservasi ini akan dibatalkan.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Ya, batalkan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _scheduleError = null;
      _cancelling = true;
    });
    try {
      await (widget.reservationService ?? ReservationService(ApiClient()))
          .cancel(
            id: widget.reservationId,
            reason:
                'Dibatalkan oleh peserta melalui halaman penjadwalan pickup.',
          );
      if (mounted) Navigator.pop<Pickup>(context);
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          if (error.isUnauthenticated) {
            _sessionExpiredMessage = error.displayMessage;
            _retryExpiredAction = _cancelReservation;
          } else {
            _scheduleError = error.displayMessage;
          }
        });
      }
    } on FormatException catch (error) {
      if (mounted) setState(() => _scheduleError = error.message);
    } finally {
      if (mounted) setState(() => _cancelling = false);
    }
  }

  Future<void> _retryAfterSessionError() async {
    final retry = _retryExpiredAction;
    if (retry == null) return;
    setState(() => _sessionExpiredMessage = null);
    await retry();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final location = pickupLocationLabel(widget.location);
    final canPickDate = DateTime.now().isBefore(widget.resourceDeadline);
    final isProvider = widget.currentUserId == widget.providerId;
    final isReceiver = widget.currentUserId == widget.receiverId;
    final reservationAccepted =
        widget.reservationStatus == ReservationStatus.accepted;
    final canSchedule =
        isProvider &&
        reservationAccepted &&
        !widget.pickupExists &&
        widget.contactsReady &&
        widget.location.isNotEmpty &&
        canPickDate;
    if (_sessionExpiredMessage != null) {
      return Scaffold(
        appBar: _appHeader(context),
        body: Column(
          children: [
            if (_menuOpen) _pickupMenu(context),
            Expanded(
              child: MessageView(
                icon: Icons.cloud_off_outlined,
                message: _sessionExpiredMessage!,
                onRetry: _retryAfterSessionError,
              ),
            ),
          ],
        ),
      );
    }
    return Scaffold(
      appBar: _appHeader(context),
      body: Column(
        children: [
          if (_menuOpen) _pickupMenu(context),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.pageInset),
              children: [
                Text(
                  'Atur pickup',
                  style: Theme.of(context).textTheme.headlineLarge,
                ),
                const SizedBox(height: AppSpacing.small),
                Text(
                  'RSV-${widget.reservationId.toString().padLeft(3, '0')} · '
                  '${isProvider
                      ? 'Anda provider'
                      : isReceiver
                      ? 'Anda receiver'
                      : 'Peserta reservasi'}',
                  style: Theme.of(context).textTheme.bodyLarge
                      ?.copyWith(color: colors.onSurfaceVariant),
                ),
                const SizedBox(height: AppSpacing.large),
                if (!isProvider)
                  _accessNotice(
                    context,
                    'Akses khusus provider',
                    'Hanya provider pada reservation ini yang dapat menjadwalkan pickup.',
                  ),
                if (isProvider && !reservationAccepted)
                  _accessNotice(
                    context,
                    'Reservation belum dapat dijadwalkan',
                    'Form hanya tersedia untuk reservation berstatus ACCEPTED.',
                  ),
                if (isProvider && reservationAccepted && widget.pickupExists)
                  _accessNotice(
                    context,
                    'Pickup sudah dijadwalkan',
                    'Reservation ini sudah memiliki pickup.',
                  ),
                if (isProvider &&
                    reservationAccepted &&
                    !widget.pickupExists &&
                    !widget.contactsReady)
                  _accessNotice(
                    context,
                    'Kontak belum lengkap',
                    'Nomor WhatsApp provider dan receiver harus tersedia sebelum pickup dijadwalkan.',
                  ),
                if (isProvider &&
                    reservationAccepted &&
                    !widget.pickupExists &&
                    widget.location.isEmpty)
                  _accessNotice(
                    context,
                    'Lokasi kesepakatan tidak tersedia',
                    'Pickup tidak dapat dijadwalkan tanpa lokasi dari accepted snapshot.',
                  ),
                if (isProvider &&
                    reservationAccepted &&
                    !widget.pickupExists &&
                    !canPickDate)
                  _accessNotice(
                    context,
                    'Batas resource sudah lewat',
                    'Jadwal pickup tidak dapat dibuat setelah batas resource.',
                  ),
                if (_scheduleError != null && !canSchedule) ...[
                  const SizedBox(height: AppSpacing.small),
                  Text(_scheduleError!, style: TextStyle(color: colors.error)),
                ],
                if (canSchedule)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.large),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Catat waktu yang sudah disepakati',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: AppSpacing.medium),
                          Text(
                            'Jadwal harus berada sebelum batas resource.',
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: colors.onSurfaceVariant),
                          ),
                          const SizedBox(height: AppSpacing.large),
                          Text(
                            'Tanggal pickup',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: AppSpacing.small),
                          OutlinedButton.icon(
                            onPressed: canPickDate
                                ? () async {
                                    final picked = await showDatePicker(
                                      context: context,
                                      initialDate: _date,
                                      firstDate: _nowWib,
                                      lastDate: _deadlineWib,
                                    );
                                    if (picked != null) {
                                      setState(() {
                                        _date = picked;
                                        _scheduleError = null;
                                      });
                                    }
                                  }
                                : null,
                            icon: const Icon(Icons.calendar_today_outlined),
                            label: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(pickupDateLabel(_date)),
                            ),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(50),
                              alignment: Alignment.centerLeft,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.large),
                          Text(
                            'Waktu (WIB)',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: AppSpacing.small),
                          OutlinedButton.icon(
                            onPressed: () async {
                              final picked = await showTimePicker(
                                context: context,
                                initialTime: _time,
                              );
                              if (picked != null) {
                                setState(() {
                                  _time = picked;
                                  _scheduleError = null;
                                });
                              }
                            },
                            icon: const Icon(Icons.schedule_outlined),
                            label: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                '${_time.hour.toString().padLeft(2, '0')}.${_time.minute.toString().padLeft(2, '0')}',
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(50),
                              alignment: Alignment.centerLeft,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.medium),
                          Text(
                            'Pickup harus sebelum ${pickupDateTimeLabel(widget.resourceDeadline)}.',
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: colors.onSurfaceVariant),
                          ),
                          if (_scheduleError != null) ...[
                            const SizedBox(height: AppSpacing.small),
                            Text(
                              _scheduleError!,
                              style: TextStyle(color: colors.error),
                            ),
                          ],
                          const SizedBox(height: AppSpacing.large),
                          Text(
                            'Instruksi pickup',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: AppSpacing.small),
                          TextField(
                            controller: _instructions,
                            maxLength: 2000,
                            minLines: 4,
                            maxLines: 6,
                            decoration: const InputDecoration(
                              hintText: 'Instruksi untuk pengambilan resource.',
                            ),
                          ),
                          const SizedBox(height: AppSpacing.small),
                          Text(
                            'Lokasi mengikuti kesepakatan: $location.',
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: colors.onSurfaceVariant),
                          ),
                          const SizedBox(height: AppSpacing.large),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: _submitting || _cancelling
                                  ? null
                                  : _submit,
                              child: _submitting
                                  ? const CircularProgressIndicator()
                                  : const Text('Simpan jadwal'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (isProvider &&
                    reservationAccepted &&
                    !widget.pickupExists) ...[
                  const SizedBox(height: AppSpacing.medium),
                  Center(
                    child: TextButton(
                      onPressed: _submitting || _cancelling
                          ? null
                          : _cancelReservation,
                      child: _cancelling
                          ? const Text('Membatalkan…')
                          : const Text('Batalkan reservasi'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  PickupModuleHeader _appHeader(BuildContext context) => PickupModuleHeader(
    onHome: () {
      Navigator.of(context).popUntil((route) => route.isFirst);
      widget.onNavigate?.call('Beranda');
    },
    onMenu: () => setState(() => _menuOpen = !_menuOpen),
    menuOpen: _menuOpen,
    onAccount: widget.onAccount,
    onAccountItemSelected: widget.onAccountItemSelected ?? widget.onNavigate,
  );

  Widget _pickupMenu(BuildContext context) => PickupNavigationMenu(
    destinations: const ['Cari resource', 'Papan request'],
    onSelected: (destination) {
      setState(() => _menuOpen = false);
      if (widget.onNavigate != null) {
        Navigator.of(context).popUntil((route) => route.isFirst);
        widget.onNavigate!(destination);
      } else {
        Navigator.of(context).pop();
      }
    },
  );

  Widget _accessNotice(BuildContext context, String title, String message) =>
      Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.large),
        child: Card(
          color: Theme.of(context).colorScheme.tertiaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.large),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: AppSpacing.small),
                Text(message),
              ],
            ),
          ),
        ),
      );
}
