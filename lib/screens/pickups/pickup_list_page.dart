import 'package:flutter/material.dart';

import '../../models/pickup.dart';
import '../../models/reservation.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/status_badge.dart';
import 'pickup_detail_page.dart';
import 'pickup_formatters.dart';
import 'pickup_role.dart';

class PickupListPage extends StatefulWidget {
  const PickupListPage({
    super.key,
    this.pickups = const [],
    this.reservationsById = const {},
    this.onRoleFilterChanged,
  });

  /// Pass results from GET /api/v1/pickups/ when the API layer is connected.
  final List<Pickup> pickups;

  /// Reservation detail payloads keyed by reservation ID, when already loaded.
  final Map<int, Reservation> reservationsById;
  final ValueChanged<PickupRole?>? onRoleFilterChanged;

  @override
  State<PickupListPage> createState() => _PickupListPageState();
}

class _PickupListPageState extends State<PickupListPage> {
  PickupStatus? _status;
  PickupRole? _role;

  @override
  Widget build(BuildContext context) {
    final filtered = widget.pickups
        .where((pickup) => _status == null || pickup.status == _status)
        .toList();
    final colors = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.pageInset,
        AppSpacing.extraLarge,
        AppSpacing.pageInset,
        AppSpacing.extraLarge,
      ),
      children: [
        Text(
          'PICKUP / FULFILLMENT',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            fontFamily: 'Silkscreen',
            color: colors.primary,
            fontWeight: FontWeight.w400,
            fontVariations: const [FontVariation.weight(400)],
            letterSpacing: 2.16,
          ),
        ),
        const SizedBox(height: AppSpacing.small),
        Text(
          'Pickup saya',
          style: Theme.of(context).textTheme.headlineLarge?.copyWith(
            fontWeight: FontWeight.w700,
            fontVariations: const [FontVariation.weight(700)],
          ),
        ),
        const SizedBox(height: AppSpacing.small),
        Text(
          'Jadwal aktif dan riwayat pickup reservasi yang kamu ikuti.',
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: AppSpacing.extraLarge),
        _fieldLabel(context, 'Status pickup'),
        const SizedBox(height: AppSpacing.small),
        DropdownButtonFormField<PickupStatus?>(
          initialValue: _status,
          style: Theme.of(context).textTheme.bodyLarge,
          decoration: const InputDecoration(),
          items: [
            const DropdownMenuItem(value: null, child: Text('Semua status')),
            ...PickupStatus.values.map(
              (value) => DropdownMenuItem(
                value: value,
                child: Text(pickupStatusLabel(value)),
              ),
            ),
          ],
          onChanged: (value) => setState(() => _status = value),
        ),
        const SizedBox(height: AppSpacing.large),
        _fieldLabel(context, 'Peran'),
        const SizedBox(height: AppSpacing.small),
        DropdownButtonFormField<PickupRole?>(
          initialValue: _role,
          style: Theme.of(context).textTheme.bodyLarge,
          decoration: const InputDecoration(),
          items: const [
            DropdownMenuItem(value: null, child: Text('Semua peran')),
            DropdownMenuItem(
              value: PickupRole.provider,
              child: Text('Provider'),
            ),
            DropdownMenuItem(
              value: PickupRole.receiver,
              child: Text('Receiver'),
            ),
          ],
          onChanged: (value) {
            setState(() => _role = value);
            widget.onRoleFilterChanged?.call(value);
          },
        ),
        const SizedBox(height: AppSpacing.extraLarge),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Jadwal dan riwayat',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
                fontVariations: const [FontVariation.weight(600)],
              ),
            ),
            Text(
              '${filtered.length} pickup',
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: colors.onSurfaceVariant),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.large),
        if (filtered.isEmpty)
          _emptyState(context)
        else
          ...filtered.map(
            (pickup) => Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.large),
              child: _pickupCard(context, pickup),
            ),
          ),
        const SizedBox(height: 44),
        Text(
          'Pembayaran dan koordinasi dilakukan langsung antara peserta.',
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: AppSpacing.small),
        Text(
          '© ${DateTime.now().year} Food Rescue',
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: colors.onSurfaceVariant),
        ),
      ],
    );
  }

  Widget _pickupCard(BuildContext context, Pickup pickup) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.large),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'RSV-${pickup.reservationId.toString().padLeft(3, '0')}',
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: colors.onSurfaceVariant),
                ),
                StatusBadge(
                  label: pickupStatusLabel(pickup.status),
                  tone: _tone(pickup.status),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.large),
            Text(
              'PICKUP-${pickup.id?.toString().padLeft(3, '0') ?? '—'}',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                fontVariations: const [FontVariation.weight(600)],
              ),
            ),
            const SizedBox(height: AppSpacing.large),
            _info(
              context,
              'Waktu pickup',
              pickupDateTimeLabel(pickup.scheduledAt),
            ),
            const SizedBox(height: AppSpacing.large),
            _info(context, 'Lokasi', pickupLocationLabel(pickup.location)),
            const SizedBox(height: AppSpacing.large),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PickupDetailPage(
                      pickup: pickup,
                      role: _role,
                      reservation:
                          widget.reservationsById[pickup.reservationId],
                    ),
                  ),
                ),
                child: const Text('Lihat detail pickup'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyState(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.extraLarge),
      child: Column(
        children: [
          const Icon(Icons.event_busy_outlined, size: 34),
          const SizedBox(height: AppSpacing.medium),
          Text(
            'Belum ada pickup',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              fontSize: 20,
              height: 1.4,
              fontWeight: FontWeight.w600,
              fontVariations: const [FontVariation.weight(600)],
            ),
          ),
          const SizedBox(height: AppSpacing.small),
          Text(
            'Pickup yang terkait dengan akunmu akan muncul di sini.',
            style: Theme.of(context).textTheme.bodyLarge,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
  );

  Widget _fieldLabel(BuildContext context, String label) => Text(
    label,
    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
      fontWeight: FontWeight.w600,
      fontVariations: const [FontVariation.weight(600)],
    ),
  );

  Widget _info(BuildContext context, String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
      const SizedBox(height: AppSpacing.extraSmall),
      Text(
        value,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w500,
          fontVariations: const [FontVariation.weight(500)],
        ),
      ),
    ],
  );

  StatusBadgeTone _tone(PickupStatus status) => switch (status) {
    PickupStatus.scheduled || PickupStatus.completed => StatusBadgeTone.success,
    PickupStatus.noShow => StatusBadgeTone.danger,
    PickupStatus.cancelled => StatusBadgeTone.neutral,
  };
}
