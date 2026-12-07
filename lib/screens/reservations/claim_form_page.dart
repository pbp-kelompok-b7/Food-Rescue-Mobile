// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../api/api_client.dart';
import '../../api/api_exception.dart';
import '../../services/reservation_service.dart';
import '../../theme/app_spacing.dart';
import 'reservation_detail_page.dart';
import 'reservation_widgets.dart';

class ClaimFormPage extends StatefulWidget {
  const ClaimFormPage({super.key, this.listingId, this.service});

  final int? listingId;
  final ReservationService? service;

  @override
  State<ClaimFormPage> createState() => _ClaimFormPageState();
}

class _ClaimFormPageState extends State<ClaimFormPage> {
  late final ReservationService _service =
      widget.service ?? ReservationService(ApiClient());
  final _listingIdController = TextEditingController();
  final _quantityController = TextEditingController();

  Map<String, dynamic>? _listing;
  Object? _loadError;
  Object? _submitError;
  String? _quantityError;
  bool _loading = false;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final id = widget.listingId;
    if (id != null) {
      _listingIdController.text = id.toString();
      _loadListing(id);
    }
  }

  @override
  void dispose() {
    _listingIdController.dispose();
    _quantityController.dispose();
    super.dispose();
  }

  Future<void> _loadListing([int? requestedId]) async {
    final id = requestedId ?? int.tryParse(_listingIdController.text.trim());
    if (id == null || id < 1) {
      setState(() {
        _listing = null;
        _loadError = const FormatException('Masukkan ID listing yang valid.');
      });
      return;
    }

    setState(() {
      _loading = true;
      _loadError = null;
      _submitError = null;
      _listing = null;
    });
    try {
      final listing = await _service.fetchListing(id);
      if (mounted) setState(() => _listing = listing);
    } on ApiException catch (error) {
      if (mounted) setState(() => _loadError = error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String? _quantityValidationMessage() {
    final value = double.tryParse(_quantityController.text.trim());
    if (value == null || !value.isFinite || value <= 0) {
      return 'Masukkan jumlah lebih dari nol.';
    }
    final available = double.tryParse(
      _listing?['quantity_available']?.toString() ?? '',
    );
    if (available != null && value > available) {
      return 'Jumlah melebihi stok yang tersedia.';
    }
    return null;
  }

  Future<void> _submit() async {
    final listing = _listing;
    if (listing == null || _submitting) return;
    final validation = _quantityValidationMessage();
    if (validation != null) {
      setState(() {
        _quantityError = validation;
        _submitError = const FormatException('Periksa jumlah yang dimasukkan.');
      });
      return;
    }
    final id = listing['id'] as int;
    setState(() {
      _submitting = true;
      _quantityError = null;
      _submitError = null;
    });
    try {
      final reservation = await _service.claimListing(
        listingId: id,
        quantity: _quantityController.text.trim(),
      );
      if (!mounted) return;
      await Navigator.of(context).pushReplacement<void, void>(
        MaterialPageRoute(
          builder: (_) =>
              ReservationDetailPage(id: reservation.id, service: _service),
        ),
      );
    } on ApiException catch (error) {
      if (mounted) {
        final quantityErrors = error.errors
            .where((fieldError) => fieldError.field == 'quantity')
            .toList(growable: false);
        setState(() {
          _submitError = error;
          _quantityError = quantityErrors.isEmpty
              ? null
              : quantityErrors.first.message;
        });
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final listing = _listing;
    final available = listing?['quantity_available']?.toString();
    final unit = listing?['unit']?.toString() ?? '';
    final mode = listing?['mode']?.toString();
    final unitPrice = listing?['unit_price']?.toString();
    final deadline = DateTime.tryParse(
      listing?['available_until']?.toString() ?? '',
    );
    final owner = listing?['owner'];
    final ownerName = owner is Map<String, dynamic>
        ? owner['display_name']?.toString()
        : null;

    return Scaffold(
      appBar: AppBar(title: const Text('Ajukan claim')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.pageInset),
          children: [
            Text(
              'MATCH / RESERVASI',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: AppSpacing.small),
            Text('Claim listing', style: theme.textTheme.headlineMedium),
            const SizedBox(height: AppSpacing.small),
            Text(
              'Masukkan ID listing untuk melihat resource yang tersedia. '
              'Jumlah dan harga akan diverifikasi kembali oleh server.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.large),
            TextField(
              controller: _listingIdController,
              enabled: widget.listingId == null && !_loading,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'ID listing',
                hintText: 'Contoh: 12',
                border: OutlineInputBorder(),
              ),
              onChanged: (_) {
                if (_listing != null || _loadError != null) {
                  setState(() {
                    _listing = null;
                    _loadError = null;
                  });
                }
              },
            ),
            const SizedBox(height: AppSpacing.small),
            OutlinedButton.icon(
              onPressed: _loading ? null : () => _loadListing(),
              icon: _loading
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.search),
              label: Text(_loading ? 'Memuat listing…' : 'Muat listing'),
            ),
            if (_loadError != null) ...[
              const SizedBox(height: AppSpacing.medium),
              MessageView(
                icon: Icons.cloud_off_outlined,
                message: describeError(_loadError!),
                onRetry: () => _loadListing(),
              ),
            ],
            if (listing != null) ...[
              const SizedBox(height: AppSpacing.large),
              Card(
                margin: EdgeInsets.zero,
                color: theme.colorScheme.surface,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.control),
                  side: BorderSide(color: theme.colorScheme.outlineVariant),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.large),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        listing['title']?.toString() ?? 'Listing',
                        style: theme.textTheme.titleLarge,
                      ),
                      const SizedBox(height: AppSpacing.small),
                      Text(
                        [
                          ownerName,
                          available == null
                              ? null
                              : '$available $unit tersedia',
                          mode == 'SELL' && unitPrice != null
                              ? '${formatPrice(unitPrice)} / $unit'
                              : null,
                          mode == 'DONATE' ? 'Donasi' : null,
                        ].whereType<String>().join(' · '),
                      ),
                      if (listing['location']
                          case final Map<String, dynamic> location) ...[
                        const SizedBox(height: AppSpacing.small),
                        Text(
                          location['area']?.toString() ?? '',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                      if (deadline != null) ...[
                        const SizedBox(height: AppSpacing.small),
                        Text('Batas resource: ${formatDateTime(deadline)}'),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.large),
              TextField(
                controller: _quantityController,
                enabled: !_submitting,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Jumlah ($unit)',
                  helperText: available == null
                      ? null
                      : 'Tersedia $available $unit.',
                  errorText: _quantityError,
                  border: const OutlineInputBorder(),
                ),
                onChanged: (_) {
                  if (_quantityError != null || _submitError != null) {
                    setState(() {
                      _quantityError = null;
                      _submitError = null;
                    });
                  }
                },
              ),
              if (_submitError != null) ...[
                const SizedBox(height: AppSpacing.medium),
                Text(
                  describeError(_submitError!),
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ],
              const SizedBox(height: AppSpacing.large),
              FilledButton.icon(
                onPressed: _submitting ? null : _submit,
                icon: _submitting
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.handshake_outlined),
                label: Text(_submitting ? 'Mengajukan…' : 'Ajukan claim'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
