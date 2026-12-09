import 'package:flutter/material.dart';

import '../../models/pickup.dart';
import '../../models/reservation.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/status_badge.dart';
import 'pickup_formatters.dart';
import 'pickup_navigation_menu.dart';

class EditPickupInstructionsPage extends StatefulWidget {
  const EditPickupInstructionsPage({
    super.key,
    required this.pickup,
    this.reservation,
    this.canEdit = false,
    this.onNavigate,
    this.onAccount,
    this.onAccountItemSelected,
  });

  final Pickup pickup;
  final Reservation? reservation;
  /// Must be derived from the related reservation deadline/status by caller.
  final bool canEdit;
  final ValueChanged<String>? onNavigate;
  final VoidCallback? onAccount;
  final ValueChanged<String>? onAccountItemSelected;

  @override
  State<EditPickupInstructionsPage> createState() => _EditPickupInstructionsPageState();
}

class _EditPickupInstructionsPageState extends State<EditPickupInstructionsPage> {
  late final TextEditingController _instructions;
  bool _menuOpen = false;

  @override
  void initState() {
    super.initState();
    _instructions = TextEditingController(text: widget.pickup.instructions ?? '');
  }

  @override
  void dispose() {
    _instructions.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final pickup = widget.pickup;
    final canEdit = widget.canEdit && pickup.status == PickupStatus.scheduled;
    final wideLayout = MediaQuery.sizeOf(context).width >= 761;
    return Scaffold(
      appBar: PickupModuleHeader(
        onHome: () {
          Navigator.of(context).popUntil((route) => route.isFirst);
          widget.onNavigate?.call('Beranda');
        },
        onMenu: () => setState(() => _menuOpen = !_menuOpen),
        menuOpen: _menuOpen,
        onAccount: widget.onAccount,
        onAccountItemSelected:
            widget.onAccountItemSelected ?? widget.onNavigate,
      ),
      body: Column(children: [
        if (_menuOpen)
          PickupNavigationMenu(
            destinations: const ['Cari resource', 'Papan request'],
            onSelected: _onMenuDestination,
          ),
        Expanded(child: ListView(
          padding: EdgeInsets.symmetric(
            horizontal: wideLayout ? 48 : AppSpacing.extraLarge,
            vertical: wideLayout ? 48 : 32,
          ),
          children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => Navigator.of(context).pop(),
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
            ),
            icon: const Icon(Icons.arrow_back, size: 16),
            label: const Text('Kembali ke detail pickup'),
          ),
        ),
        const SizedBox(height: AppSpacing.extraLarge),
        Text('Edit instruksi pickup', style: Theme.of(context).textTheme.headlineLarge),
        const SizedBox(height: AppSpacing.medium),
        Text('RSV-${pickup.reservationId.toString().padLeft(3, '0')} · Anda provider',
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: colors.onSurfaceVariant)),
        const SizedBox(height: AppSpacing.medium),
        Align(
          alignment: Alignment.centerLeft,
          child: StatusBadge(
            label: pickupStatusLabel(pickup.status),
            tone: switch (pickup.status) {
              PickupStatus.scheduled || PickupStatus.completed => StatusBadgeTone.success,
              PickupStatus.noShow => StatusBadgeTone.danger,
              PickupStatus.cancelled => StatusBadgeTone.neutral,
            },
          ),
        ),
        const SizedBox(height: AppSpacing.medium),
        Text('Perbarui petunjuk pengambilan untuk receiver. Waktu dan lokasi pickup tetap mengikuti kesepakatan.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant)),
        const SizedBox(height: AppSpacing.extraLarge),
        if (!canEdit) ...[
          Container(
            padding: _sectionPadding(context),
            decoration: BoxDecoration(
              color: colors.surface,
              border: Border(
                left: BorderSide(color: colors.tertiary, width: 4),
                top: BorderSide(color: colors.outlineVariant),
                right: BorderSide(color: colors.outlineVariant),
                bottom: BorderSide(color: colors.outlineVariant),
              ),
              borderRadius: BorderRadius.circular(AppRadius.control),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0A000000),
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Text(
              'Instruksi hanya dapat diedit provider selama pickup berstatus terjadwal dan batas resource belum lewat.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.large),
        ],
        if (widget.reservation case final reservation?) ...[
          _resourceSummary(context, pickup, reservation),
          const SizedBox(height: AppSpacing.extraLarge),
        ],
        _sectionCard(context, child: Padding(
          padding: _sectionPadding(context),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Perbarui instruksi pickup', style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              fontVariations: const [FontVariation.weight(700)],
            )),
            const SizedBox(height: AppSpacing.medium),
            Text('Tanggal dan waktu sudah disepakati. Hanya instruksi yang dapat diubah.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant)),
            const SizedBox(height: 20),
            LayoutBuilder(builder: (context, constraints) {
              final dateField = _readOnlyField(
                context,
                'Tanggal pickup',
                pickupDateLabel(pickup.scheduledAt),
              );
              final timeField = _readOnlyField(
                context,
                'Waktu (WIB)',
                _pickupTimeLabel(pickup.scheduledAt),
              );
              if (constraints.maxWidth < 520) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    dateField,
                    const SizedBox(height: AppSpacing.large),
                    timeField,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: dateField),
                  const SizedBox(width: AppSpacing.large),
                  Expanded(child: timeField),
                ],
              );
            }),
            const SizedBox(height: 20),
            _label(context, 'Instruksi pickup'),
            const SizedBox(height: AppSpacing.small),
            TextField(
              controller: _instructions,
              enabled: canEdit,
              maxLength: 2000,
              minLines: 5,
              maxLines: 7,
              onChanged: (_) => setState(() {}),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: canEdit ? colors.onSurface : colors.onSurfaceVariant,
              ),
              buildCounter: (context, {
                required currentLength,
                required isFocused,
                maxLength,
              }) => const SizedBox.shrink(),
              decoration: InputDecoration(
                filled: true,
                fillColor: canEdit ? colors.surface : colors.surfaceContainerHighest,
                constraints: const BoxConstraints(minHeight: 44),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.medium,
                  vertical: AppSpacing.medium,
                ),
                hintText: 'Contoh: Temui saya di pintu utama. Bawa tas untuk membawa resource.',
                disabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.control),
                  borderSide: BorderSide(color: colors.outline),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.small),
            Text('Maksimal 2.000 karakter. Kosongkan untuk menghapus instruksi.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant)),
            const SizedBox(height: AppSpacing.small),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                '${_instructions.text.length}/2.000 karakter',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.small),
            Text('Lokasi mengikuti kesepakatan: ${pickupLocationLabel(pickup.location)}.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant)),
            const SizedBox(height: AppSpacing.medium),
            SizedBox(width: double.infinity, child: FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(44),
              ),
              onPressed: canEdit && _instructions.text.trim().isNotEmpty
                  ? () => Navigator.pop(context, _instructions.text.trim())
                  : null,
              child: const Text('Simpan instruksi'),
            )),
            const SizedBox(height: 20),
            SizedBox(width: double.infinity, child: TextButton(
              onPressed: () => Navigator.pop(context),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF256238),
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                minimumSize: const Size.fromHeight(44),
              ),
              child: const Text('Batal'),
            )),
          ]),
        )),
        ])),
      ]),
    );
  }

  Widget _label(BuildContext context, String label) => Text(
    label,
    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
      color: Theme.of(context).colorScheme.onSurface,
      fontWeight: FontWeight.w600,
      fontVariations: const [FontVariation.weight(600)],
    ),
  );

  Widget _readOnlyField(BuildContext context, String label, String value) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(context, label),
        const SizedBox(height: AppSpacing.small),
        InputDecorator(
          decoration: InputDecoration(
            enabled: false,
            filled: true,
            fillColor: colors.surfaceContainerHighest,
            constraints: const BoxConstraints(minHeight: 44),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.medium,
              vertical: 10,
            ),
            disabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.control),
              borderSide: BorderSide(color: colors.outline),
            ),
          ),
          child: Text(
            value,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }

  Widget _sectionCard(BuildContext context, {required Widget child}) => Card(
    margin: EdgeInsets.zero,
    elevation: 0,
    color: Theme.of(context).colorScheme.surface,
    surfaceTintColor: Colors.transparent,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.control),
      side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
    ),
    child: child,
  );

  EdgeInsets _sectionPadding(BuildContext context) => EdgeInsets.all(
    MediaQuery.sizeOf(context).width >= 761
        ? AppSpacing.extraLarge
        : AppSpacing.large,
  );

  Widget _resourceSummary(
    BuildContext context,
    Pickup pickup,
    Reservation reservation,
  ) {
    final terms = reservation.acceptedSnapshot ?? reservation.terms;
    final resourceType = _supplyLabel(terms.resourceType ?? terms.category);
    final quantity = terms.quantity == null
        ? null
        : '${_quantityText(terms.quantity!)}${terms.unit == null ? '' : ' ${terms.unit}'}'
            '${terms.mode == null ? '' : ' · ${_supplyLabel(terms.mode)}'}';
    final deadline = DateTime.tryParse(terms.resourceDeadline ?? '');
    final location = pickupLocationLabel(terms.location ?? pickup.location);
    final colors = Theme.of(context).colorScheme;

    return _sectionCard(
      context,
      child: Padding(
        padding: _sectionPadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (resourceType.isNotEmpty)
              Text(resourceType, style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: colors.onSurfaceVariant)),
            if (terms.title?.isNotEmpty == true) ...[
              const SizedBox(height: AppSpacing.small),
              Text(terms.title!, style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                fontVariations: const [FontVariation.weight(600)],
              )),
            ],
            const SizedBox(height: AppSpacing.large),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _summaryValue(context, 'Provider', reservation.provider.displayName)),
                const SizedBox(width: AppSpacing.medium),
                Expanded(child: _summaryValue(context, 'Receiver', reservation.receiver.displayName)),
              ],
            ),
            if (quantity != null) ...[
              const SizedBox(height: AppSpacing.large),
              _summaryValue(context, 'Jumlah & cara berbagi', quantity),
            ],
            if (deadline != null) ...[
              const SizedBox(height: AppSpacing.large),
              _summaryValue(context, 'Batas konsumsi', pickupDateTimeLabel(deadline)),
            ],
            const SizedBox(height: AppSpacing.large),
            _summaryValue(context, 'Lokasi resource', location),
            if (terms.condition?.isNotEmpty == true) ...[
              const SizedBox(height: AppSpacing.large),
              _summaryValue(context, 'Kondisi resource', terms.condition!),
            ],
          ],
        ),
      ),
    );
  }

  Widget _summaryValue(BuildContext context, String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: Theme.of(context).textTheme.bodyMedium?.copyWith(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      )),
      const SizedBox(height: AppSpacing.extraSmall),
      Text(value, style: Theme.of(context).textTheme.bodyLarge),
    ],
  );

  String _supplyLabel(String? value) {
    if (value == null || value.isEmpty) return '';
    const labels = {
      'PACKAGED_FOOD_SURPLUS': 'Makanan kemasan',
      'COMPOSTABLE_FOOD_WASTE': 'Sisa organik',
      'DONATE': 'Donasi',
      'SELL': 'Jual',
    };
    return labels[value] ?? value.replaceAll('_', ' ');
  }

  String _quantityText(String value) => value.contains('.')
      ? value.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '')
      : value;

  String _pickupTimeLabel(DateTime value) {
    final jakarta = value.toUtc().add(const Duration(hours: 7));
    return '${jakarta.hour.toString().padLeft(2, '0')}.'
        '${jakarta.minute.toString().padLeft(2, '0')}';
  }

  void _onMenuDestination(String destination) {
    setState(() => _menuOpen = false);
    Navigator.of(context).popUntil((route) => route.isFirst);
    widget.onNavigate?.call(destination);
  }
}
