import 'package:flutter/material.dart';

import '../../models/pickup.dart';
import '../../theme/app_spacing.dart';
import 'pickup_formatters.dart';

class EditPickupInstructionsPage extends StatefulWidget {
  const EditPickupInstructionsPage({
    super.key,
    required this.pickup,
    this.canEdit = false,
  });

  final Pickup pickup;
  /// Must be derived from the related reservation deadline/status by caller.
  final bool canEdit;

  @override
  State<EditPickupInstructionsPage> createState() => _EditPickupInstructionsPageState();
}

class _EditPickupInstructionsPageState extends State<EditPickupInstructionsPage> {
  late final TextEditingController _instructions;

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
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Kembali ke detail pickup',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Edit instruksi pickup'),
      ),
      body: ListView(padding: const EdgeInsets.all(AppSpacing.pageInset), children: [
        Text('Edit instruksi pickup', style: Theme.of(context).textTheme.headlineLarge),
        const SizedBox(height: AppSpacing.small),
        Text('RSV-${pickup.reservationId.toString().padLeft(3, '0')} · Anda provider',
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: colors.onSurfaceVariant)),
        const SizedBox(height: AppSpacing.medium),
        Text('Perbarui petunjuk pengambilan untuk receiver. Waktu dan lokasi pickup tetap mengikuti kesepakatan.',
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: colors.onSurfaceVariant)),
        const SizedBox(height: AppSpacing.large),
        if (!canEdit) ...[
          Card(color: colors.tertiaryContainer, child: const Padding(
            padding: EdgeInsets.all(AppSpacing.large),
            child: Text('Instruksi hanya dapat diedit provider selama pickup berstatus terjadwal dan batas resource belum lewat.'),
          )),
          const SizedBox(height: AppSpacing.large),
        ],
        Card(child: Padding(
          padding: const EdgeInsets.all(AppSpacing.large),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Perbarui instruksi pickup', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: AppSpacing.small),
            Text('Tanggal dan waktu tetap mengikuti jadwal pickup.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant)),
            const SizedBox(height: AppSpacing.large),
            _label(context, 'Tanggal dan waktu pickup'),
            const SizedBox(height: AppSpacing.small),
            InputDecorator(
              decoration: const InputDecoration(),
              child: Text(pickupDateTimeLabel(pickup.scheduledAt)),
            ),
            const SizedBox(height: AppSpacing.large),
            _label(context, 'Instruksi pickup'),
            const SizedBox(height: AppSpacing.small),
            TextField(
              controller: _instructions,
              enabled: canEdit,
              maxLength: 2000,
              minLines: 5,
              maxLines: 7,
              decoration: const InputDecoration(
                hintText: 'Instruksi untuk pengambilan resource.',
              ),
            ),
            const SizedBox(height: AppSpacing.small),
            Text('Lokasi mengikuti kesepakatan: ${pickupLocationLabel(pickup.location)}.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant)),
            const SizedBox(height: AppSpacing.large),
            SizedBox(width: double.infinity, child: FilledButton(
              onPressed: canEdit ? () => Navigator.pop(context, _instructions.text.trim()) : null,
              child: const Text('Simpan instruksi'),
            )),
            const SizedBox(height: AppSpacing.small),
            SizedBox(width: double.infinity, child: OutlinedButton(
              onPressed: () => Navigator.pop(context), child: const Text('Batal'),
            )),
          ]),
        )),
      ]),
    );
  }

  Widget _label(BuildContext context, String label) =>
      Text(label, style: Theme.of(context).textTheme.titleMedium);
}
