import 'package:flutter/material.dart';

import '../../models/pickup.dart';
import '../../models/reservation.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/status_badge.dart';
import 'edit_pickup_instructions_page.dart';
import 'pickup_formatters.dart';
import 'pickup_role.dart';
import '../reservations/reservation_detail_page.dart';

class PickupDetailPage extends StatelessWidget {
  const PickupDetailPage({
    super.key,
    required this.pickup,
    required this.role,
    this.reservation,
    this.canEditInstructions = false,
    this.onConfirmReceipt,
    this.onMarkNoShow,
    this.onCancelReservation,
    this.onSaveInstructions,
    this.onContactCounterparty,
    this.onOpenLocation,
    this.onViewReservation,
  });

  final Pickup pickup;
  final PickupRole? role;
  final Reservation? reservation;
  /// Caller derives this from the associated accepted reservation/deadline.
  final bool canEditInstructions;
  final Future<void> Function(Pickup pickup)? onConfirmReceipt;
  final Future<void> Function(Pickup pickup, String reason)? onMarkNoShow;
  final Future<void> Function(Pickup pickup)? onCancelReservation;
  final Future<void> Function(Pickup pickup, String instructions)? onSaveInstructions;
  final VoidCallback? onContactCounterparty;
  final VoidCallback? onOpenLocation;
  final VoidCallback? onViewReservation;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isProvider = role == PickupRole.provider;
    final isReceiver = role == PickupRole.receiver;
    final isScheduled = pickup.status == PickupStatus.scheduled;
    final location = pickupLocationLabel(pickup.location);
    final terms = reservation?.acceptedSnapshot;
    final deadline = DateTime.tryParse(terms?.resourceDeadline ?? '');
    final canConfirmReceipt = isReceiver && isScheduled &&
        reservation?.status == ReservationStatus.accepted &&
        deadline != null && DateTime.now().isBefore(deadline);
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
              _primaryAction(context, 'Konfirmasi penerimaan', () => _confirmReceipt(context)),
            if (isScheduled && isProvider && DateTime.now().isAfter(pickup.scheduledAt))
              _dangerAction(context, 'Tandai tidak hadir', () => _markNoShow(context)),
            if (isScheduled && isProvider && canEditInstructions) ...[
              const SizedBox(height: AppSpacing.small),
              _secondaryAction(context, 'Edit instruksi pickup', () => _editInstructions(context)),
            ],
            if (isScheduled && role != null && onCancelReservation != null) ...[
              const SizedBox(height: AppSpacing.medium),
              Center(child: TextButton(
                onPressed: () => _cancelReservation(context),
                child: const Text('Batalkan reservasi'),
              )),
            ],
            if ((pickup.status == PickupStatus.completed || isScheduled) && reservation != null) ...[
              if (reservation!.contact?.whatsappUrl?.isNotEmpty == true ||
                  reservation!.contact?.whatsappNumber?.isNotEmpty == true) ...[
                const SizedBox(height: AppSpacing.medium),
                _secondaryAction(context, 'Hubungi ${isReceiver ? 'provider' : 'receiver'}',
                  onContactCounterparty),
              ],
              const SizedBox(height: AppSpacing.medium),
              _secondaryAction(context, 'Buka lokasi', onOpenLocation),
              const SizedBox(height: AppSpacing.medium),
              _secondaryAction(context, 'Lihat reservasi',
                () => _viewReservation(context)),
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

  Widget _primaryAction(BuildContext context, String label, VoidCallback action) =>
      SizedBox(width: double.infinity, child: FilledButton(onPressed: action, child: Text(label)));

  Widget _dangerAction(BuildContext context, String label, VoidCallback action) =>
      SizedBox(width: double.infinity, child: FilledButton(
        style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
        onPressed: action, child: Text(label),
      ));

  Widget _secondaryAction(BuildContext context, String label, VoidCallback? action) =>
      SizedBox(width: double.infinity, child: OutlinedButton(onPressed: action, child: Text(label)));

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
    await _runAction(context, onConfirmReceipt == null
        ? null : () => onConfirmReceipt!(pickup));
  }

  Future<void> _markNoShow(BuildContext context) async {
    final reason = await showDialog<String>(context: context, builder: (dialogContext) {
      final controller = TextEditingController();
      String? error;
      return StatefulBuilder(builder: (dialogContext, setDialogState) => AlertDialog(
        title: const Text('Tandai pickup tidak hadir?'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Jika receiver tidak hadir, pickup dan reservasi akan ditandai sesuai aturan no-show.'),
          const SizedBox(height: AppSpacing.large),
          TextField(
            controller: controller,
            maxLength: 1000,
            maxLines: 4,
            onChanged: (_) => setDialogState(() => error = null),
            decoration: InputDecoration(labelText: 'Alasan no-show (wajib)', errorText: error),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Batal')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
            onPressed: () {
              if (controller.text.trim().isEmpty) {
                setDialogState(() => error = 'Alasan wajib diisi.');
                return;
              }
              Navigator.pop(dialogContext, controller.text.trim());
            },
            child: const Text('Ya, tandai tidak hadir'),
          ),
        ],
      ));
    });
    if (reason == null || !context.mounted) return;
    await _runAction(context, onMarkNoShow == null
        ? null : () => onMarkNoShow!(pickup, reason));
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
      await _runAction(context, () => onCancelReservation!(pickup));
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

  Future<void> _runAction(BuildContext context, Future<void> Function()? action) async {
    if (action == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Aksi ini belum terhubung ke API.')),
      );
      return;
    }
    await action();
  }

  Future<void> _editInstructions(BuildContext context) async {
    final instructions = await Navigator.push<String>(context,
      MaterialPageRoute(builder: (_) => EditPickupInstructionsPage(
        pickup: pickup,
        canEdit: canEditInstructions,
      )),
    );
    if (instructions == null || !context.mounted) return;
    await _runAction(context, onSaveInstructions == null
        ? null : () => onSaveInstructions!(pickup, instructions));
  }

  void _viewReservation(BuildContext context) {
    if (onViewReservation != null) {
      onViewReservation!();
      return;
    }
    Navigator.push<void>(context, MaterialPageRoute(
      builder: (_) => ReservationDetailPage(id: pickup.reservationId),
    ));
  }
}
