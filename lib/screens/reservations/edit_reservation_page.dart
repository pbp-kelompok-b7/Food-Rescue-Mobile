// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../api/api_client.dart';
import '../../api/api_exception.dart';
import '../../models/reservation.dart';
import '../../models/request_amount.dart';
import '../../models/user_ref.dart';
import '../../services/reservation_service.dart';
import '../../theme/app_spacing.dart';
import 'reservation_widgets.dart';

class EditReservationPage extends StatefulWidget {
  const EditReservationPage({
    super.key,
    required this.reservation,
    this.service,
  });

  final Reservation reservation;
  final ReservationService? service;

  @override
  State<EditReservationPage> createState() => _EditReservationPageState();
}

class _EditReservationPageState extends State<EditReservationPage> {
  late final ReservationService _service =
      widget.service ?? ReservationService(ApiClient());
  late Reservation _reservation = widget.reservation;
  late final TextEditingController _quantityController = TextEditingController(
    text: widget.reservation.terms.quantity ?? '',
  );
  UserRef? _viewer;
  Object? _loadError;
  Object? _submitError;
  bool _loadingViewer = true;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _loadViewer();
  }

  @override
  void dispose() {
    _quantityController.dispose();
    super.dispose();
  }

  Future<void> _loadViewer() async {
    try {
      final viewer = await _service.currentViewer();
      if (mounted) setState(() => _viewer = viewer);
    } on ApiException catch (error) {
      if (mounted) setState(() => _loadError = error);
    } on FormatException catch (error) {
      if (mounted) setState(() => _loadError = error);
    } finally {
      if (mounted) setState(() => _loadingViewer = false);
    }
  }

  Future<void> _save() async {
    final unit = _reservation.terms.unit ?? '';
    final quantity = resourceQuantityAmount(
      _quantityController.text,
      unit: unit,
    );
    if (quantity == null) {
      setState(
        () => _submitError = const FormatException(
          'Jumlah harus lebih dari nol, maksimal 3 angka desimal, dan '
          'bilangan bulat untuk satuan selain kg.',
        ),
      );
      return;
    }
    if (_submitting) return;

    setState(() {
      _submitting = true;
      _submitError = null;
    });
    try {
      final updated = await _service.revise(
        id: _reservation.id,
        quantity: requestDecimalInput(_quantityController.text),
        expectedVersion: _reservation.version,
      );
      if (mounted) Navigator.of(context).pop(updated);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _submitError = error);
      if (error.statusCode == 409) {
        try {
          final latest = await _service.detail(_reservation.id);
          if (!mounted) return;
          setState(() {
            _reservation = latest;
            _quantityController.text = latest.terms.quantity ?? '';
          });
        } on ApiException catch (refreshError) {
          if (mounted) setState(() => _loadError = refreshError);
        } on FormatException catch (refreshError) {
          if (mounted) setState(() => _loadError = refreshError);
        }
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final terms = _reservation.terms;
    final isPending = _reservation.status == ReservationStatus.pending;
    final isSubmitter = _viewer?.id == _reservation.submittedById;
    final canSubmit =
        !_loadingViewer &&
        _loadError == null &&
        _viewer != null &&
        isPending &&
        isSubmitter;

    return Scaffold(
      appBar: AppBar(title: const Text('Ubah jumlah')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.pageInset),
          children: [
            Text(
              '${reservationReference(_reservation.id)} · '
              '${reservationSourceLabel(_reservation.sourceType)}',
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.small),
            Text('Revisi pengajuan', style: theme.textTheme.headlineMedium),
            const SizedBox(height: AppSpacing.medium),
            reservationStatusBadge(_reservation.status),
            const SizedBox(height: AppSpacing.large),
            Text(
              '${terms.title ?? 'Resource'} · '
              '${formatDecimal(terms.quantity)} ${terms.unit ?? ''}',
            ),
            const SizedBox(height: AppSpacing.small),
            Text(
              'Hanya jumlah yang dapat diubah. Harga, satuan, sumber, dan '
              'pihak transaksi tetap mengikuti pengajuan awal.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (_loadingViewer) ...[
              const SizedBox(height: AppSpacing.large),
              const Center(child: CircularProgressIndicator()),
            ],
            if (_loadError != null) ...[
              const SizedBox(height: AppSpacing.large),
              Text(
                describeError(_loadError!),
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ],
            if (!_loadingViewer &&
                _loadError == null &&
                (_viewer == null || !isSubmitter || !isPending)) ...[
              const SizedBox(height: AppSpacing.large),
              Text(
                _viewer == null
                    ? 'Masuk ke akun pengaju untuk merevisi reservasi.'
                    : !isPending
                    ? 'Hanya reservasi yang masih menunggu keputusan yang dapat direvisi.'
                    : 'Hanya pengaju reservasi yang dapat mengubah jumlah.',
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ],
            const SizedBox(height: AppSpacing.large),
            TextField(
              controller: _quantityController,
              enabled: canSubmit && !_submitting,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Jumlah baru (${terms.unit ?? ''})',
                helperText: 'Masukkan jumlah lebih dari nol.',
                border: const OutlineInputBorder(),
              ),
            ),
            if (_submitError != null) ...[
              const SizedBox(height: AppSpacing.medium),
              Text(
                describeError(_submitError!),
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ],
            const SizedBox(height: AppSpacing.large),
            FilledButton(
              onPressed: canSubmit && !_submitting ? _save : null,
              child: _submitting
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Simpan jumlah'),
            ),
          ],
        ),
      ),
    );
  }
}
