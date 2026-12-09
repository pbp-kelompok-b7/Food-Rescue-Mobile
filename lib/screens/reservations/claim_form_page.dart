// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../api/api_client.dart';
import '../../api/api_exception.dart';
import '../../models/request_amount.dart';
import '../../services/reservation_service.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/mobile_app_footer.dart';
import '../../widgets/mobile_app_header.dart';
import 'reservation_detail_page.dart';
import 'reservation_widgets.dart';

class ClaimFormPage extends StatefulWidget {
  const ClaimFormPage({
    super.key,
    this.onNavigate,
    required this.listingId,
    this.service,
    this.onHome,
    this.onMenu,
    this.onAccount,
    this.onBackToListing,
  });

  final int listingId;
  final ReservationService? service;
  final VoidCallback? onHome;
  final VoidCallback? onMenu;
  final VoidCallback? onAccount;
  final VoidCallback? onBackToListing;

  final ValueChanged<String>? onNavigate;

  @override
  State<ClaimFormPage> createState() => _ClaimFormPageState();
}

class _ClaimFormPageState extends State<ClaimFormPage> {
  late final ReservationService _service =
      widget.service ?? ReservationService(ApiClient());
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
    _loadListing();
  }

  @override
  void dispose() {
    _quantityController.dispose();
    super.dispose();
  }

  Future<void> _loadListing() async {
    setState(() {
      _loading = true;
      _loadError = null;
      _submitError = null;
      _listing = null;
    });
    try {
      final listing = await _service.fetchListing(widget.listingId);
      if (mounted) setState(() => _listing = listing);
    } on ApiException catch (error) {
      if (mounted) setState(() => _loadError = error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String? _quantityValidationMessage() {
    final unit = _listing?['unit']?.toString() ?? '';
    final quantity = resourceQuantityAmount(
      _quantityController.text,
      unit: unit,
    );
    if (quantity == null) {
      return unit.toLowerCase() == 'kg'
          ? 'Masukkan jumlah lebih dari nol dengan maksimal 3 angka desimal.'
          : 'Masukkan jumlah lebih dari nol dalam bilangan bulat.';
    }
    final available = requestDecimalAmount(
      _listing?['quantity_available']?.toString(),
      places: 3,
    );
    if (available != null && quantity > available) {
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
    final title = listing['title']?.toString() ?? 'listing ini';
    final unit = listing['unit']?.toString() ?? '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Ajukan claim ini?'),
        content: Text(
          'Kamu akan mengajukan ${formatDecimal(_quantityController.text)} '
          '$unit untuk "$title". Provider akan '
          'meninjau pengajuan sebelum jumlah dialokasikan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Periksa kembali'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Ya, ajukan claim'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final id = listing['id'] as int;
    setState(() {
      _submitting = true;
      _quantityError = null;
      _submitError = null;
    });
    try {
      final reservation = await _service.claimListing(
        listingId: id,
        quantity: requestDecimalInput(_quantityController.text),
      );
      if (!mounted) return;
      await Navigator.of(context).pushReplacement<void, void>(
        MaterialPageRoute(
          builder: (_) => ReservationDetailPage(
            onNavigate: widget.onNavigate,
            id: reservation.id,
            service: _service,
            onHome: widget.onHome,
            onMenu: widget.onMenu,
            onAccount: widget.onAccount,
          ),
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
    final availableLabel = available == null ? null : formatDecimal(available);
    final unit = listing?['unit']?.toString() ?? '';
    final mode = listing?['mode']?.toString();
    final unitPrice = listing?['unit_price']?.toString();
    final title = listing?['title']?.toString() ?? 'Listing';
    final resourceCategory =
        listing?['category']?.toString() ??
        listing?['resource_type']?.toString() ??
        'Resource';
    final deadline = DateTime.tryParse(
      listing?['available_until']?.toString() ?? '',
    );
    final owner = listing?['owner'];
    final ownerName = owner is Map<String, dynamic>
        ? owner['display_name']?.toString()
        : null;
    final location = listing?['location'];
    final locationText = location is Map<String, dynamic>
        ? [
            location['label']?.toString(),
            location['area']?.toString(),
          ].whereType<String>().where((value) => value.isNotEmpty).join(', ')
        : null;
    final condition = listing == null
        ? null
        : [
                listing['packaging_status']?.toString(),
                listing['condition']?.toString(),
                listing['storage_notes']?.toString(),
                listing['allergen_notes']?.toString(),
              ]
              .whereType<String>()
              .where((value) => value.trim().isNotEmpty)
              .join(' ');
    final sharing = mode == 'SELL'
        ? 'Jual · ${formatPrice(unitPrice)} / $unit'
        : 'Donasi';
    final quantityAndMode = availableLabel == null
        ? sharing
        : '$availableLabel $unit tersedia · $sharing';

    return Scaffold(
      appBar: MobileAppHeader(
        onHome:
            widget.onHome ??
            () {
              Navigator.of(context).maybePop();
            },
        onMenu:
            widget.onMenu ??
            () {
              Navigator.of(context).maybePop();
            },
        onAccount: widget.onAccount,
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.pageInset,
                vertical: AppSpacing.extraLarge,
              ),
              children: [
                InkWell(
                  onTap: () {
                    Navigator.of(context).maybePop();
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.extraSmall,
                    ),
                    child: Text(
                      '← Reservasi saya',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.medium),
                Text(
                  'Ajukan claim',
                  style: theme.textTheme.headlineMedium?.copyWith(fontSize: 22),
                ),
                const SizedBox(height: AppSpacing.small),
                Text(
                  'SUP-${widget.listingId.toString().padLeft(3, '0')} · Anda receiver\n'
                  '$title · ${availableLabel ?? '—'} $unit · $sharing',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.extraLarge),
                if (_loading && listing == null)
                  const Padding(
                    padding: EdgeInsets.symmetric(
                      vertical: AppSpacing.extraLarge,
                    ),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                if (_loadError != null) ...[
                  MessageView(
                    icon: Icons.cloud_off_outlined,
                    message: describeError(_loadError!),
                    onRetry: _loadListing,
                  ),
                ],
                if (listing != null) ...[
                  Card(
                    margin: EdgeInsets.zero,
                    color: theme.colorScheme.surface,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.control),
                      side: BorderSide(color: theme.colorScheme.outlineVariant),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.extraLarge),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Berapa yang kamu butuhkan?',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontSize: 20,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.large),
                          Text(
                            'Jumlah ($unit)',
                            style: theme.textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                              fontVariations: const [FontVariation.weight(700)],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.small),
                          TextField(
                            controller: _quantityController,
                            enabled: !_submitting,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              helperText: availableLabel == null
                                  ? null
                                  : 'Tersedia $availableLabel $unit. Pilih 1–$availableLabel $unit.',
                              errorText: _quantityError,
                            ),
                            onChanged: (_) {
                              if (_quantityError != null ||
                                  _submitError != null) {
                                setState(() {
                                  _quantityError = null;
                                  _submitError = null;
                                });
                              }
                            },
                          ),
                          const SizedBox(height: AppSpacing.large),
                          Text(
                            'Cara berbagi',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.extraSmall),
                          Text(
                            sharing,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                              fontVariations: const [FontVariation.weight(700)],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.large),
                          Text(
                            'Provider akan meninjau pengajuanmu sebelum jumlah dialokasikan.',
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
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
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: _submitting ? null : _submit,
                              child: _submitting
                                  ? const SizedBox.square(
                                      dimension: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Text('Ajukan claim'),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.medium),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton(
                              onPressed: _submitting
                                  ? null
                                  : widget.onBackToListing ??
                                        () {
                                          Navigator.of(context).maybePop();
                                        },
                              child: const Text('Kembali ke listing'),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.medium),
                          Text(
                            'Periksa kondisi dan deadline sebelum mengajukan.',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.extraLarge),
                  ReservationAgreementSummary(
                    reference:
                        'SUP-${widget.listingId.toString().padLeft(3, '0')} · $resourceCategory',
                    title: title,
                    provider: ownerName ?? 'Provider',
                    receiver: 'Anda',
                    quantityAndMode: quantityAndMode,
                    deadline: deadline == null
                        ? null
                        : formatDateTime(deadline),
                    location: locationText,
                    condition: condition,
                  ),
                  const TransactionFooter(),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
