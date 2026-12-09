import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../api/api_client.dart';
import '../../api/api_exception.dart';
import '../../models/pickup.dart';
import '../../models/reservation.dart';
import '../../services/pickup_service.dart';
import '../../services/reservation_service.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/mobile_app_footer.dart';
import '../reservations/reservation_widgets.dart'
    show MessageView, formatDecimal;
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
    this.terms,
    this.providerName,
    this.receiverName,
    this.receiverWhatsappUrl,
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
  final ReservationTerms? terms;
  final String? providerName;
  final String? receiverName;
  final String? receiverWhatsappUrl;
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
  late TimeOfDay _time;
  final _instructions = TextEditingController();
  String? _scheduleError;
  String? _sessionExpiredMessage;
  Future<void> Function()? _retryExpiredAction;
  bool _submitting = false;
  bool _cancelling = false;
  bool _menuOpen = false;
  Reservation? _reservationSummary;

  @override
  void initState() {
    super.initState();
    if (widget.terms == null) _loadReservationSummary();
    final suggested = _minuteFloor(_nowWib.add(const Duration(hours: 1)));
    final last = _lastAvailableMinute;
    final initial = suggested.isAfter(last) ? last : suggested;
    _date = initial;
    _time = TimeOfDay.fromDateTime(initial);
  }

  Future<void> _loadReservationSummary() async {
    try {
      final reservation =
          await (widget.reservationService ?? ReservationService(ApiClient()))
              .detail(widget.reservationId);
      if (mounted) setState(() => _reservationSummary = reservation);
    } on ApiException {
      // The schedule form can still use the reservation details passed by its caller.
    } on FormatException {
      // Keep the form usable if the optional agreement summary cannot be parsed.
    }
  }

  @override
  void dispose() {
    _instructions.dispose();
    super.dispose();
  }

  DateTime get _nowWib => DateTime.now().toUtc().add(const Duration(hours: 7));

  DateTime get _deadlineWib =>
      widget.resourceDeadline.toUtc().add(const Duration(hours: 7));

  DateTime _minuteFloor(DateTime value) => DateTime.utc(
    value.year,
    value.month,
    value.day,
    value.hour,
    value.minute,
  );

  DateTime get _firstAvailableMinute =>
      _minuteFloor(_nowWib).add(const Duration(minutes: 1));

  DateTime get _lastAvailableMinute =>
      _minuteFloor(_deadlineWib.subtract(const Duration(microseconds: 1)));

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
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        final colors = theme.colorScheme;
        return Dialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.pageInset,
            vertical: AppSpacing.extraLarge,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.dialog),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 350),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.extraLarge),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Batalkan reservasi?',
                    style: theme.textTheme.titleLarge?.copyWith(fontSize: 20),
                  ),
                  const SizedBox(height: AppSpacing.medium),
                  Text(
                    'Kesepakatan dan jadwal pickup yang belum selesai akan '
                    'dibatalkan. Alokasi resource dilepas.',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.large),
                  OutlinedButton(
                    onPressed: () => Navigator.pop(dialogContext, false),
                    child: const Text('Batal'),
                  ),
                  const SizedBox(height: AppSpacing.medium),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.error,
                      foregroundColor: colors.onError,
                    ),
                    onPressed: () => Navigator.pop(dialogContext, true),
                    child: const Text('Ya, batalkan'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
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
    final canPickDate = !_firstAvailableMinute.isAfter(_lastAvailableMinute);
    final isProvider = widget.currentUserId == widget.providerId;
    final isReceiver = widget.currentUserId == widget.receiverId;
    final reservationAccepted =
        widget.reservationStatus == ReservationStatus.accepted;
    final terms =
        widget.terms ??
        _reservationSummary?.acceptedSnapshot ??
        _reservationSummary?.terms;
    final agreementLocation = terms?.location == null
        ? location
        : pickupLocationLabel(terms!.location!);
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
                InkWell(
                  onTap: _backToReservations,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.extraSmall,
                    ),
                    child: Text(
                      '← Reservasi saya',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.medium),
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
                const SizedBox(height: AppSpacing.medium),
                Align(
                  alignment: Alignment.centerLeft,
                  child: StatusBadge(
                    label: _scheduleStatusLabel,
                    tone: StatusBadgeTone.neutral,
                  ),
                ),
                const SizedBox(height: AppSpacing.large),
                if (terms != null) ...[
                  _agreementCard(
                    context,
                    terms,
                    agreementLocation,
                    widget.providerName ??
                        _reservationSummary?.provider.displayName,
                    widget.receiverName ??
                        _reservationSummary?.receiver.displayName,
                  ),
                  const SizedBox(height: AppSpacing.large),
                ],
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
                    'Tidak ada waktu pickup yang tersedia',
                    'Jadwal dipilih dalam satuan menit dan harus sebelum batas resource.',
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
                                      initialDate:
                                          _date.isBefore(_firstAvailableMinute)
                                          ? _firstAvailableMinute
                                          : _date,
                                      firstDate: _firstAvailableMinute,
                                      lastDate: _lastAvailableMinute,
                                    );
                                    if (mounted && picked != null) {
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
                            decoration: const InputDecoration(counterText: ''),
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
                          if (_receiverContactUrl != null) ...[
                            const SizedBox(height: AppSpacing.medium),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton(
                                onPressed: _submitting || _cancelling
                                    ? null
                                    : _contactReceiver,
                                child: const Text('Hubungi receiver'),
                              ),
                            ),
                          ],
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
                      ),
                    ),
                  ),
                if (isProvider &&
                    reservationAccepted &&
                    !widget.pickupExists &&
                    !canSchedule) ...[
                  const SizedBox(height: AppSpacing.medium),
                  Center(
                    child: TextButton(
                      onPressed: _cancelling ? null : _cancelReservation,
                      child: _cancelling
                          ? const Text('Membatalkan…')
                          : const Text('Batalkan reservasi'),
                    ),
                  ),
                ],
                const TransactionFooter(),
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
    onAccountItemSelected:
        widget.onAccountItemSelected ??
        widget.onNavigate ??
        _navigateAccountItem,
  );

  void _navigateAccountItem(String item) {
    if (item == 'Profil saya') {
      widget.onAccount?.call();
      return;
    }
    _onMenuDestination(item);
  }

  String get _scheduleStatusLabel => widget.pickupExists
      ? 'Pickup sudah dijadwalkan'
      : widget.reservationStatus == ReservationStatus.accepted
      ? 'Belum dijadwalkan'
      : 'Belum dapat dijadwalkan';

  String? get _receiverContactUrl {
    final contact = _reservationSummary?.contact;
    final url = widget.receiverWhatsappUrl ?? contact?.whatsappUrl;
    if (url?.isNotEmpty == true) return url;
    final number = contact?.whatsappNumber?.replaceAll(RegExp(r'\D'), '');
    return number?.isNotEmpty == true ? 'https://wa.me/$number' : null;
  }

  Future<void> _contactReceiver() async {
    final url = _receiverContactUrl;
    if (url == null) return;
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  void _backToReservations() {
    final navigator = Navigator.of(context);
    if (widget.terms != null && widget.onNavigate != null) {
      navigator.popUntil((route) => route.isFirst);
      widget.onNavigate!('Reservasi');
      return;
    }
    final routesToPop = widget.terms == null ? 2 : 1;
    for (var index = 0; index < routesToPop && navigator.canPop(); index++) {
      navigator.pop();
    }
  }

  Widget _agreementCard(
    BuildContext context,
    ReservationTerms terms,
    String location,
    String? providerName,
    String? receiverName,
  ) {
    final theme = Theme.of(context);
    final parsedDeadline = DateTime.tryParse(terms.resourceDeadline ?? '');
    Widget row(String label, String? value, {bool emphasized = false}) {
      if (value == null || value.trim().isEmpty) {
        return const SizedBox.shrink();
      }
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.large),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.small),
            Text(
              value,
              style: emphasized
                  ? theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontVariations: const [FontVariation.weight(700)],
                    )
                  : theme.textTheme.bodyLarge,
            ),
          ],
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.large),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _resourceTypeLabel(terms.resourceType ?? terms.category),
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (terms.title?.isNotEmpty == true) ...[
              const SizedBox(height: AppSpacing.small),
              Text(
                terms.title!,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  fontVariations: const [FontVariation.weight(700)],
                ),
              ),
              const SizedBox(height: AppSpacing.large),
            ],
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: row('Provider', providerName ?? 'Provider')),
                Expanded(child: row('Receiver', receiverName ?? 'Receiver')),
              ],
            ),
            row(
              'Jumlah & cara berbagi',
              [
                if (terms.quantity != null)
                  '${formatDecimal(terms.quantity)} ${terms.unit ?? ''}'.trim(),
                if (terms.mode != null)
                  terms.mode == 'SELL' ? 'Jual' : 'Donasi',
              ].join(' · '),
              emphasized: true,
            ),
            row(
              'Batas konsumsi',
              parsedDeadline == null
                  ? null
                  : pickupDateTimeLabel(parsedDeadline),
            ),
            row('Lokasi resource', location),
            row('Kondisi resource', terms.condition),
          ],
        ),
      ),
    );
  }

  String _resourceTypeLabel(String? value) => switch (value) {
    'PACKAGED_FOOD_SURPLUS' => 'Makanan kemasan',
    'COMPOSTABLE_FOOD_WASTE' => 'Sisa organik',
    null || '' => 'Resource',
    _ => value.replaceAll('_', ' ').toLowerCase(),
  };

  Widget _pickupMenu(BuildContext context) => PickupNavigationMenu(
    destinations: const ['Cari resource', 'Papan request'],
    onSelected: _onMenuDestination,
  );

  void _onMenuDestination(String destination) {
    setState(() => _menuOpen = false);
    Navigator.of(context).popUntil((route) => route.isFirst);
    widget.onNavigate?.call(destination);
  }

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
