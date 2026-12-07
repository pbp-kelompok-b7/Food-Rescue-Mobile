import 'package:flutter/material.dart';

import '../../api/api_client.dart';
import '../../api/api_exception.dart';
import '../../models/pickup.dart';
import '../../models/reservation.dart';
import '../../models/user_ref.dart';
import '../../services/pickup_service.dart';
import '../../services/reservation_service.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/status_badge.dart';
import 'edit_pickup_instructions_page.dart';
import 'pickup_formatters.dart';
import 'pickup_role.dart';
import '../reservations/reservation_detail_page.dart';
import '../reservations/reservation_widgets.dart' show MessageView;

class PickupDetailPage extends StatefulWidget {
  const PickupDetailPage({
    super.key,
    required this.pickup,
    this.pickupService,
    this.reservationService,
    this.onContactCounterparty,
    this.onOpenLocation,
    this.onViewReservation,
  });

  final Pickup pickup;
  final PickupService? pickupService;
  final ReservationService? reservationService;
  final VoidCallback? onContactCounterparty;
  final VoidCallback? onOpenLocation;
  final VoidCallback? onViewReservation;

  @override
  State<PickupDetailPage> createState() => _PickupDetailPageState();
}

class _PickupDetailPageState extends State<PickupDetailPage> {
  late final ApiClient _client = ApiClient();
  late final PickupService _pickupService =
      widget.pickupService ?? PickupService(_client);
  late final ReservationService _reservationService =
      widget.reservationService ?? ReservationService(_client);

  late Pickup pickup = widget.pickup;
  Reservation? reservation;
  UserRef? _viewer;
  bool _loading = true;
  bool _busy = false;
  Object? _loadError;
  String? _actionError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  PickupRole? get role {
    final userId = _viewer?.id;
    if (userId == null || reservation == null) return null;
    if (userId == reservation!.provider.id) return PickupRole.provider;
    if (userId == reservation!.receiver.id) return PickupRole.receiver;
    return null;
  }

  bool get canEditInstructions {
    final deadline = DateTime.tryParse(
      reservation?.acceptedSnapshot?.resourceDeadline ?? '',
    );
    return role == PickupRole.provider &&
        reservation?.status == ReservationStatus.accepted &&
        pickup.status == PickupStatus.scheduled &&
        deadline != null && DateTime.now().isBefore(deadline);
  }

  Future<void> _load() async {
    setState(() { _loading = true; _loadError = null; });
    try {
      final pickupId = widget.pickup.id;
      if (pickupId == null) throw const FormatException('ID pickup tidak tersedia.');
      final loadedPickup = await _pickupService.detail(pickupId);
      final loadedReservation = await _reservationService.detail(loadedPickup.reservationId);
      final viewer = await _reservationService.currentViewer();
      if (!mounted) return;
      setState(() {
        pickup = loadedPickup;
        reservation = loadedReservation;
        _viewer = viewer;
      });
    } on ApiException catch (error) {
      if (mounted) setState(() => _loadError = error);
    } on FormatException catch (error) {
      if (mounted) setState(() => _loadError = error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _refreshAfterAction(Pickup updated) async {
    if (mounted) setState(() => pickup = updated);
    final refreshedPickup = updated.id == null
        ? updated
        : await _pickupService.detail(updated.id!);
    final refreshedReservation = await _reservationService.detail(updated.reservationId);
    if (!mounted) return;
    setState(() {
      pickup = refreshedPickup;
      reservation = refreshedReservation;
      _actionError = null;
    });
  }

  Future<void> _performAction(Future<Pickup> Function() action) async {
    setState(() { _busy = true; _actionError = null; });
    try {
      final updated = await action();
      await _refreshAfterAction(updated);
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          if (error.isUnauthenticated) {
            _loadError = error;
          } else {
            _actionError = error.displayMessage;
          }
        });
      }
    } on FormatException catch (error) {
      if (mounted) setState(() => _actionError = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isProvider = role == PickupRole.provider;
    final isReceiver = role == PickupRole.receiver;
    final isScheduled = pickup.status == PickupStatus.scheduled;
    final location = pickupLocationLabel(pickup.location);
    final terms = reservation?.acceptedSnapshot;
    final deadline = DateTime.tryParse(terms?.resourceDeadline ?? '');
    final beforeDeadline = deadline != null && DateTime.now().isBefore(deadline);
    final eligibleReservation = reservation?.status == ReservationStatus.accepted;
    final canConfirmReceipt = isReceiver && eligibleReservation && isScheduled &&
        beforeDeadline;
    final canMarkNoShow = isProvider && eligibleReservation && isScheduled &&
        DateTime.now().isAfter(pickup.scheduledAt) && beforeDeadline;
    final canCancel = role != null && eligibleReservation && isScheduled && beforeDeadline;

    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Detail pickup')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (_loadError != null) {
      final message = _loadError is ApiException
          ? (_loadError as ApiException).displayMessage
          : (_loadError as FormatException).message;
      return Scaffold(
        appBar: AppBar(title: const Text('Detail pickup')),
        body: MessageView(
          icon: Icons.cloud_off_outlined,
          message: message,
          onRetry: _load,
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Kembali ke daftar pickup',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Detail pickup'),
      ),
      body: ListView(padding: const EdgeInsets.all(AppSpacing.pageInset), children: [
        Text('← Reservasi saya', style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: colors.primary)),
        const SizedBox(height: AppSpacing.extraLarge),
        Text(_heading, style: Theme.of(context).textTheme.headlineLarge),
        const SizedBox(height: AppSpacing.small),
        Text('RSV-${pickup.reservationId.toString().padLeft(3, '0')}'
            '${role == null ? '' : ' · Anda ${role!.label.toLowerCase()}'}',
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: colors.onSurfaceVariant)),
        const SizedBox(height: AppSpacing.medium),
        Align(alignment: Alignment.centerLeft, child: StatusBadge(
          label: pickupStatusLabel(pickup.status), tone: _tone,
        )),
        const SizedBox(height: AppSpacing.extraLarge),
        if (_actionError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.medium),
            child: Text(_actionError!, style: TextStyle(color: colors.error)),
          ),
        if (reservation != null) ...[
          _resourceSummary(context, reservation!, terms),
          const SizedBox(height: AppSpacing.large),
        ],
        Card(child: Padding(
          padding: const EdgeInsets.all(AppSpacing.large),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(pickupDateLabel(pickup.scheduledAt), style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: AppSpacing.large),
            _value(context, 'Waktu pickup', '${_pickupTimeLabel(pickup.scheduledAt)} WIB'),
            const SizedBox(height: AppSpacing.large),
            _value(context, 'Lokasi', location),
            const SizedBox(height: AppSpacing.large),
            _value(context, 'Instruksi provider', pickup.instructions?.isNotEmpty == true
              ? pickup.instructions! : 'Tidak ada instruksi tambahan.'),
            const SizedBox(height: AppSpacing.large),
            if (pickup.status == PickupStatus.completed)
              _notice(context, 'Pickup selesai',
                'Receiver mengonfirmasi seluruh resource telah diterima.',
                backgroundColor: colors.primaryContainer),
            if (pickup.status == PickupStatus.noShow)
              _notice(context, 'Pickup tidak hadir', 'Pickup tercatat tidak hadir.'),
            if (pickup.status == PickupStatus.cancelled)
              _notice(context, 'Pickup dibatalkan', 'Pickup berstatus dibatalkan.'),
            if (canConfirmReceipt)
              _primaryAction(context, 'Konfirmasi penerimaan', () => _confirmReceipt(context), disabled: _busy),
            if (canMarkNoShow)
              _dangerAction(context, 'Tandai tidak hadir', () => _markNoShow(context), disabled: _busy),
            if (isScheduled && isProvider && canEditInstructions) ...[
              const SizedBox(height: AppSpacing.small),
              _secondaryAction(context, 'Edit instruksi pickup', () => _editInstructions(context), disabled: _busy),
            ],
            if (canCancel) ...[
              const SizedBox(height: AppSpacing.medium),
              Center(child: TextButton(
                onPressed: _busy ? null : () => _cancelReservation(context),
                child: const Text('Batalkan reservasi'),
              )),
            ],
            if ((pickup.status == PickupStatus.completed || isScheduled) && reservation != null) ...[
              if (reservation!.contact?.whatsappUrl?.isNotEmpty == true ||
                  reservation!.contact?.whatsappNumber?.isNotEmpty == true) ...[
                const SizedBox(height: AppSpacing.medium),
                _secondaryAction(context, 'Hubungi ${isReceiver ? 'provider' : 'receiver'}',
                  widget.onContactCounterparty),
              ],
              const SizedBox(height: AppSpacing.medium),
              _secondaryAction(context, 'Buka lokasi', widget.onOpenLocation, disabled: _busy),
              const SizedBox(height: AppSpacing.medium),
              _secondaryAction(context, 'Lihat reservasi',
                () => _viewReservation(context), disabled: _busy),
            ],
            if (canConfirmReceipt && terms != null) ...[
              const SizedBox(height: AppSpacing.small),
              Text('Konfirmasi setelah seluruh ${_quantityLabel(terms)} diterima.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant)),
            ],
          ]),
        )),
        const SizedBox(height: 44),
        Text('Pembayaran dan koordinasi dilakukan langsung antara peserta.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant)),
        const SizedBox(height: AppSpacing.small),
        Text('© ${DateTime.now().year} Food Rescue',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant)),
      ]),
    );
  }

  String get _heading => switch (pickup.status) {
    PickupStatus.scheduled => 'Pickup terjadwal',
    PickupStatus.completed => 'Pickup selesai',
    PickupStatus.noShow => 'Pickup tidak terlaksana',
    PickupStatus.cancelled => 'Pickup dibatalkan',
  };

  StatusBadgeTone get _tone => switch (pickup.status) {
    PickupStatus.scheduled || PickupStatus.completed => StatusBadgeTone.success,
    PickupStatus.noShow => StatusBadgeTone.danger,
    PickupStatus.cancelled => StatusBadgeTone.neutral,
  };

  Widget _value(BuildContext context, String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: Theme.of(context).textTheme.bodyMedium?.copyWith(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      )),
      const SizedBox(height: AppSpacing.extraSmall),
      Text(value, style: Theme.of(context).textTheme.bodyLarge),
    ],
  );

  Widget _resourceSummary(
    BuildContext context,
    Reservation reservation,
    ReservationTerms? terms,
  ) {
    if (terms == null) return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;
    final resourceLocation = pickupLocationLabel(terms.location ?? pickup.location);
    final deadline = DateTime.tryParse(terms.resourceDeadline ?? '');
    final type = _supplyLabel(terms.resourceType ?? terms.category);
    final quantity = terms.quantity == null ? null :
      '${_quantityText(terms.quantity!)}${terms.unit == null ? '' : ' ${terms.unit}'}'
      '${terms.mode == null ? '' : ' · ${_supplyLabel(terms.mode)}'}';
    return Card(child: Padding(
      padding: const EdgeInsets.all(AppSpacing.large),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (type.isNotEmpty)
          Text(type, style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: colors.onSurfaceVariant)),
        if (terms.title != null) ...[
          const SizedBox(height: AppSpacing.small),
          Text(terms.title!, style: Theme.of(context).textTheme.titleLarge),
        ],
        if (terms.title != null || type.isNotEmpty)
          const SizedBox(height: AppSpacing.large),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: _value(context, 'Provider', reservation.provider.displayName)),
          const SizedBox(width: AppSpacing.medium),
          Expanded(child: _value(context, 'Receiver', reservation.receiver.displayName)),
        ]),
        if (quantity != null) ...[
          const SizedBox(height: AppSpacing.large),
          _value(context, 'Jumlah & cara berbagi', quantity),
        ],
        if (deadline != null) ...[
          const SizedBox(height: AppSpacing.large),
          _value(context, 'Batas konsumsi', pickupDateTimeLabel(deadline)),
        ],
        const SizedBox(height: AppSpacing.large),
        _value(context, 'Lokasi resource', resourceLocation),
        if (terms.condition != null) ...[
          const SizedBox(height: AppSpacing.large),
          _value(context, 'Kondisi resource', terms.condition!),
        ],
      ]),
    ));
  }

  String _quantityLabel(ReservationTerms terms) => terms.quantity == null
      ? 'resource'
      : '${_quantityText(terms.quantity!)}${terms.unit == null ? '' : ' ${terms.unit}'}';

  String _quantityText(String value) {
    if (!value.contains('.')) return value;
    return value.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  }

  String _supplyLabel(String? value) {
    if (value == null) return '';
    const labels = {
      'PACKAGED_FOOD_SURPLUS': 'Makanan kemasan',
      'COMPOSTABLE_FOOD_WASTE': 'Sisa organik',
      'DONATE': 'Donasi',
      'SELL': 'Jual',
    };
    return labels[value] ?? value.replaceAll('_', ' ');
  }

  String _pickupTimeLabel(DateTime value) {
    final jakarta = value.toUtc().add(const Duration(hours: 7));
    return '${jakarta.hour.toString().padLeft(2, '0')}.'
        '${jakarta.minute.toString().padLeft(2, '0')}';
  }

  Widget _notice(BuildContext context, String title, String body, {Color? backgroundColor}) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(AppSpacing.large),
    decoration: BoxDecoration(
      color: backgroundColor ?? Theme.of(context).colorScheme.secondaryContainer,
      borderRadius: BorderRadius.circular(AppRadius.control),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: AppSpacing.small),
      Text(body),
    ]),
  );

  Widget _primaryAction(BuildContext context, String label, VoidCallback action,
      {bool disabled = false}) => SizedBox(width: double.infinity,
    child: FilledButton(onPressed: disabled ? null : action, child: Text(label)));

  Widget _dangerAction(BuildContext context, String label, VoidCallback action,
      {bool disabled = false}) =>
      SizedBox(width: double.infinity, child: FilledButton(
        style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
        onPressed: disabled ? null : action, child: Text(label),
      ));

  Widget _secondaryAction(BuildContext context, String label, VoidCallback? action,
      {bool disabled = false}) => SizedBox(width: double.infinity,
        child: OutlinedButton(onPressed: disabled ? null : action, child: Text(label)));

  Future<void> _confirmReceipt(BuildContext context) async {
    final terms = reservation?.acceptedSnapshot;
    final body = terms == null
        ? 'Konfirmasi setelah seluruh resource diterima. Ini bukan verifikasi pembayaran.'
        : 'Konfirmasi setelah seluruh ${_quantityLabel(terms)} diterima. Pickup akan ditandai selesai. Ini bukan verifikasi pembayaran.';
    final confirmed = await _confirmDialog(
      context,
      title: 'Konfirmasi penerimaan?',
      body: body,
      confirmLabel: 'Ya, saya sudah menerima',
    );
    if (confirmed != true || !context.mounted) return;
    await _performAction(() => _pickupService.complete(pickup.id!));
  }

  Future<void> _markNoShow(BuildContext context) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const _NoShowDialog(),
    );
    if (reason == null || !context.mounted) return;
    await _performAction(() => _pickupService.noShow(id: pickup.id!, reason: reason));
  }

  Future<void> _cancelReservation(BuildContext context) async {
    final confirmed = await _confirmDialog(
      context,
      title: 'Batalkan reservasi?',
      body: 'Kesepakatan dan jadwal pickup yang belum selesai akan dibatalkan.',
      confirmLabel: 'Ya, batalkan',
      destructive: true,
    );
    if (confirmed == true && context.mounted) {
      setState(() { _busy = true; _actionError = null; });
      try {
        await _reservationService.cancel(
          id: pickup.reservationId,
          reason: 'Dibatalkan oleh peserta melalui halaman detail pickup.',
        );
        final refreshedPickup = await _pickupService.detail(pickup.id!);
        final refreshedReservation = await _reservationService.detail(pickup.reservationId);
        if (mounted) {
          setState(() {
            pickup = refreshedPickup;
            reservation = refreshedReservation;
          });
        }
      } on ApiException catch (error) {
        if (mounted) {
          setState(() {
            if (error.isUnauthenticated) {
              _loadError = error;
            } else {
              _actionError = error.displayMessage;
            }
          });
        }
      } on FormatException catch (error) {
        if (mounted) setState(() => _actionError = error.message);
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    }
  }

  Future<bool?> _confirmDialog(
    BuildContext context, {
    required String title,
    required String body,
    required String confirmLabel,
    bool destructive = false,
  }) => showDialog<bool>(context: context, builder: (dialogContext) => AlertDialog(
    title: Text(title),
    content: Text(body),
    actions: [
      TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Batal')),
      FilledButton(
        style: destructive ? FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error) : null,
        onPressed: () => Navigator.pop(dialogContext, true),
        child: Text(confirmLabel),
      ),
    ],
  ));

  Future<void> _editInstructions(BuildContext context) async {
    final instructions = await Navigator.push<String>(context,
      MaterialPageRoute(builder: (_) => EditPickupInstructionsPage(
        pickup: pickup,
        canEdit: canEditInstructions,
      )),
    );
    if (instructions == null || !context.mounted) return;
    await _performAction(() => _pickupService.updateInstructions(
      id: pickup.id!, instructions: instructions.isEmpty ? null : instructions,
    ));
  }

  void _viewReservation(BuildContext context) {
    if (widget.onViewReservation != null) {
      widget.onViewReservation!();
      return;
    }
    Navigator.push<void>(context, MaterialPageRoute(
      builder: (_) => ReservationDetailPage(
        id: pickup.reservationId,
        service: _reservationService,
      ),
    ));
  }
}

class _NoShowDialog extends StatefulWidget {
  const _NoShowDialog();

  @override
  State<_NoShowDialog> createState() => _NoShowDialogState();
}

class _NoShowDialogState extends State<_NoShowDialog> {
  static const _maxReasonLength = 1000;

  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.pageInset,
        vertical: AppSpacing.extraLarge,
      ),
      backgroundColor: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.dialog),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 390,
          maxHeight: MediaQuery.sizeOf(context).height * 0.86,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.extraLarge),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tandai pickup tidak hadir?',
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  fontVariations: const [FontVariation.weight(700)],
                ),
              ),
              const SizedBox(height: AppSpacing.extraLarge),
              Text(
                'Jika receiver tidak hadir, pickup akan ditandai tidak hadir dan reservasi dibatalkan. Tindakan ini tidak dapat dibuka kembali.',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.extraLarge),
              Text(
                'Alasan no-show (wajib)',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.small),
              TextField(
                controller: _controller,
                maxLength: _maxReasonLength,
                minLines: 4,
                maxLines: 4,
                textAlignVertical: TextAlignVertical.top,
                onChanged: (_) => setState(() => _error = null),
                decoration: InputDecoration(
                  hintText: 'Jelaskan alasan receiver tercatat tidak hadir.',
                  errorText: _error,
                  counterText: '',
                  alignLabelWithHint: true,
                  contentPadding: const EdgeInsets.all(AppSpacing.medium),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.control),
                  ),
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '${_controller.text.length}/1.000 karakter',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.large),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Batal'),
                ),
              ),
              const SizedBox(height: AppSpacing.medium),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.error,
                    foregroundColor: colors.onError,
                  ),
                  onPressed: _submit,
                  child: const Text('Ya, tandai tidak hadir'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _submit() {
    final reason = _controller.text.trim();
    if (reason.isEmpty) {
      setState(() => _error = 'Alasan wajib diisi.');
      return;
    }
    Navigator.pop(context, reason);
  }
}
