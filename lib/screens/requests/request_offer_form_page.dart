import 'package:flutter/material.dart';

import '../../api/api_exception.dart';
import '../../models/request_amount.dart';
import '../../models/request_location.dart';
import '../../models/resource_request.dart';
import '../../services/request_service.dart';
import '../../services/reservation_service.dart';
import '../../theme/app_spacing.dart';
import 'request_app_bar.dart';
import 'request_display.dart';
import 'request_form_controls.dart';
import 'request_location_page.dart';
import 'request_sign_in_page.dart';
import '../reservations/reservation_detail_page.dart';
import '../reservations/reservation_widgets.dart'
    show MessageView, describeError, formatPrice;

class RequestOfferFormPage extends StatefulWidget {
  const RequestOfferFormPage({
    super.key,
    this.onNavigate,
    required this.requestId,
    required this.service,
    required this.requestService,
    this.chrome,
  });

  final int requestId;
  final ReservationService service;
  final RequestService requestService;
  final RequestPageChrome? chrome;

  final ValueChanged<String>? onNavigate;

  @override
  State<RequestOfferFormPage> createState() => _RequestOfferFormPageState();
}

class _RequestOfferFormPageState extends State<RequestOfferFormPage> {
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _conditionController = TextEditingController();
  final _quantityController = TextEditingController();
  final _unitPriceController = TextEditingController();
  final _storageNotesController = TextEditingController();
  final _allergenNotesController = TextEditingController();
  final _packagingStatusController = TextEditingController();

  ResourceRequest? _request;
  Object? _loadError;
  Object? _submitError;
  Map<String, String> _fieldErrors = {};
  final _additionalUses = <String>{};
  DateTime? _deadline;
  RequestLocation? _location;
  String _mode = 'DONATE';
  bool _loading = false;
  bool _submitting = false;
  bool _requiresRefresh = false;

  @override
  void initState() {
    super.initState();
    _loadRequest();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _conditionController.dispose();
    _quantityController.dispose();
    _unitPriceController.dispose();
    _storageNotesController.dispose();
    _allergenNotesController.dispose();
    _packagingStatusController.dispose();
    super.dispose();
  }

  Future<void> _loadRequest() async {
    if (_loading || _submitting) return;
    setState(() {
      _loading = true;
      _loadError = null;
      _submitError = null;
      _fieldErrors = {};
      _request = null;
    });
    try {
      final request = await widget.requestService.detail(widget.requestId);
      if (mounted) {
        setState(() {
          _request = request;
          _requiresRefresh = false;
          if (request.donateOnly) _mode = 'DONATE';
        });
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _loadError = error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _updateLocation(RequestLocation? location) {
    setState(() {
      _location = location;
      _fieldErrors.remove('location');
      if (!_requiresRefresh) _submitError = null;
    });
  }

  bool _isOfferable(ResourceRequest request) =>
      request.acceptsOffers && request.resourceType != null;

  Future<void> _pickDeadline() async {
    final deadline = await pickRequestDeadline(context, _deadline);
    if (!mounted || deadline == null) return;
    setState(() {
      _deadline = deadline;
      _fieldErrors.remove('resource_deadline');
      if (!_requiresRefresh) _submitError = null;
    });
  }

  String _decimal(TextEditingController value) =>
      requestDecimalInput(value.text);

  String _modeFor(ResourceRequest request) =>
      request.donateOnly ? 'DONATE' : _mode;

  Map<String, String> _validate(ResourceRequest request) {
    final errors = <String, String>{};
    void requiredText(String key, String value, int maxLength) {
      if (value.trim().isEmpty) {
        errors[key] = 'Wajib diisi.';
      } else if (value.trim().runes.length > maxLength) {
        errors[key] = 'Maksimal $maxLength karakter.';
      }
    }

    requiredText('title', _titleController.text, 200);
    requiredText('description', _descriptionController.text, 5000);
    requiredText('condition', _conditionController.text, 1000);

    final quantityInput = _decimal(_quantityController);
    final quantity = requestDecimalAmount(quantityInput, places: 3);
    final remaining = requestDecimalAmount(
      request.quantityRemaining,
      places: 3,
    );
    final unit = request.unit.toLowerCase();
    if (quantity == null ||
        quantity <= BigInt.zero ||
        quantityInput.split('.').first.length > 12) {
      errors['quantity'] =
          'Masukkan jumlah lebih dari nol dengan maksimal 3 angka desimal.';
    } else if (unit != 'kg' && quantity % BigInt.from(1000) != BigInt.zero) {
      errors['quantity'] = 'Satuan ini harus memakai bilangan bulat.';
    } else if (remaining != null && quantity > remaining) {
      errors['quantity'] = 'Jumlah melebihi sisa kebutuhan request.';
    }

    if (_modeFor(request) == 'SELL') {
      final priceInput = _decimal(_unitPriceController);
      final price = requestDecimalAmount(priceInput, places: 2);
      final maxPrice = request.maxUnitPrice;
      final maximum = requestDecimalAmount(maxPrice, places: 2);
      if (price == null ||
          price <= BigInt.zero ||
          priceInput.split('.').first.length > 13) {
        errors['unit_price'] =
            'Harga jual harus lebih dari nol dengan maksimal 2 angka desimal.';
      } else if (maximum != null && price > maximum) {
        errors['unit_price'] = 'Harga melebihi batas ${formatPrice(maxPrice)}.';
      }
    }

    if (_deadline == null || !_deadline!.isAfter(DateTime.now())) {
      errors['resource_deadline'] = 'Pilih batas ketersediaan di masa depan.';
    }

    if (_location == null) {
      errors['location'] = 'Pilih lokasi resource.';
    }

    for (final (key, controller, maxLength)
        in <(String, TextEditingController, int)>[
          ('storage_notes', _storageNotesController, 2000),
          ('allergen_notes', _allergenNotesController, 2000),
          ('packaging_status', _packagingStatusController, 200),
        ]) {
      if (controller.text.trim().length > maxLength) {
        errors[key] = 'Maksimal $maxLength karakter.';
      }
    }
    return errors;
  }

  Future<void> _submit() async {
    final request = _request;
    if (request == null || _submitting || _requiresRefresh) return;
    if (!_isOfferable(request)) {
      await _loadRequest();
      return;
    }
    final errors = _validate(request);
    if (errors.isNotEmpty) {
      setState(() {
        _fieldErrors = errors;
        _submitError = const FormatException(
          'Periksa informasi penawaran yang ditandai.',
        );
      });
      return;
    }

    final mode = _modeFor(request);
    final payload = <String, dynamic>{
      'resource_type': request.resourceType,
      'title': _titleController.text.trim(),
      'category': request.category,
      'description': _descriptionController.text.trim(),
      'unit': request.unit,
      'mode': mode,
      'unit_price': mode == 'DONATE' ? '0.00' : _decimal(_unitPriceController),
      'condition': _conditionController.text.trim(),
      'suitability': [
        request.intendedUse,
        if (request.resourceType == 'COMPOSTABLE_FOOD_WASTE')
          for (final use in _additionalUses)
            if (use != request.intendedUse) use,
      ],
      'location': _location!.toJson(),
      'storage_notes': _storageNotesController.text.trim().isEmpty
          ? null
          : _storageNotesController.text.trim(),
      'allergen_notes': _allergenNotesController.text.trim().isEmpty
          ? null
          : _allergenNotesController.text.trim(),
      'packaging_status': _packagingStatusController.text.trim().isEmpty
          ? null
          : _packagingStatusController.text.trim(),
      'quantity': _decimal(_quantityController),
      'resource_deadline': _deadline!.toUtc().toIso8601String(),
    };

    setState(() {
      _submitting = true;
      _fieldErrors = {};
      _submitError = null;
    });
    try {
      final reservation = await widget.service.offerToRequest(
        requestId: request.id,
        body: payload,
      );
      if (!mounted) return;
      await Navigator.of(context).pushReplacement<void, void>(
        MaterialPageRoute(
          builder: (_) => ReservationDetailPage(
            onNavigate: widget.onNavigate,
            id: reservation.id,
            service: widget.service,
          ),
        ),
      );
    } on ApiException catch (error) {
      if (mounted) {
        final mapped = <String, String>{};
        for (final item in error.errors) {
          final field = item.field;
          if (field == null) continue;
          if (field.startsWith('location.')) {
            mapped['location'] = item.message;
          } else if (field == 'resource_deadline') {
            mapped['resource_deadline'] = item.message;
          } else {
            mapped[field] = item.message;
          }
        }
        setState(() {
          _submitError = error;
          _fieldErrors = mapped;
          _requiresRefresh = error.codes.any(
            const {
              'source_not_accepting',
              'terms_mismatch',
              'insufficient_quantity',
            }.contains,
          );
        });
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Widget _textField({
    required TextEditingController controller,
    required String label,
    required String name,
    String? hint,
    int maxLines = 1,
    int? maxLength,
    TextInputType? keyboardType,
  }) {
    return RequestLabeledField(
      label: label,
      child: Semantics(
        label: label,
        child: TextField(
          controller: controller,
          enabled: !_submitting,
          minLines: maxLines,
          maxLines: maxLines,
          maxLength: maxLength,
          keyboardType: keyboardType,
          decoration: InputDecoration(
            hintText: hint,
            errorText: _fieldErrors[name],
            counterText: '',
            isDense: true,
            constraints: const BoxConstraints(minHeight: requestControlHeight),
            contentPadding: EdgeInsets.symmetric(
              horizontal: AppSpacing.medium,
              vertical: maxLines == 1 ? 10 : AppSpacing.small,
            ),
          ),
          onChanged: (_) {
            if (_submitError != null || _fieldErrors[name] != null) {
              setState(() {
                if (!_requiresRefresh) _submitError = null;
                _fieldErrors.remove(name);
              });
            }
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final request = _request;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final category = request == null
        ? null
        : requestCategoryLabel(request.category);

    return Scaffold(
      backgroundColor: requestPageColor,
      appBar: _submitting
          ? requestAppBar(context)
          : widget.chrome?.appBar(context) ?? requestAppBar(context),
      body: RequestPageBody(
        child: ListView(
          padding: requestFormPadding,
          children: [
            const RequestBackButton(),
            const SizedBox(height: AppSpacing.pageInset),
            RequestFormHeading(
              caption: 'REQUEST / TAWARKAN RESOURCE',
              title: 'Tawarkan resource',
              description: request == null
                  ? 'Tawarkan resource untuk kebutuhan yang tersedia.'
                  : 'Untuk ${requestReference(request.id)} · ${request.title ?? category}.',
            ),
            const SizedBox(height: AppSpacing.large),
            if (_loading)
              const Center(
                child: CircularProgressIndicator(
                  semanticsLabel: 'Memuat request',
                ),
              ),
            if (_loadError != null)
              MessageView(
                icon: Icons.cloud_off_outlined,
                message: describeError(_loadError!),
                onRetry: _loadRequest,
              ),
            if (request != null) ...[
              if (!_isOfferable(request)) ...[
                Text(
                  'Request ini tidak sedang menerima penawaran.',
                  style: TextStyle(color: colors.error),
                ),
                const SizedBox(height: AppSpacing.large),
              ],
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.large),
                  child: _offerFields(request, category!),
                ),
              ),
            ],
            if (widget.chrome case final chrome?) ...[
              const SizedBox(height: AppSpacing.extraLarge),
              IgnorePointer(
                ignoring: _submitting,
                child: chrome.footer(context),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _offerFields(ResourceRequest request, String category) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final type = requestResourceTypeLabel(request.resourceType);
    final remaining = request.quantityRemaining;
    final unit = request.unit.toLowerCase();
    final maxPrice = request.maxUnitPrice;
    final donateOnly = request.donateOnly;
    final location = _location;
    final detailStyle = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
      fontSize: 13,
    );
    const fieldGap = SizedBox(height: AppSpacing.large);
    const sectionGap = SizedBox(height: 28);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Resource yang ditawarkan', style: theme.textTheme.titleLarge),
        fieldGap,
        _textField(
          controller: _titleController,
          label: 'Nama resource',
          name: 'title',
          hint: 'Contoh: Ampas kopi dari kedai',
          maxLength: 200,
        ),
        fieldGap,
        _textField(
          controller: _descriptionController,
          label: 'Deskripsi',
          name: 'description',
          maxLines: 4,
          maxLength: 5000,
        ),
        fieldGap,
        Text(
          [?type, category].join(' · '),
          style: theme.textTheme.bodyMedium?.copyWith(color: colors.primary),
        ),
        fieldGap,
        _textField(
          controller: _conditionController,
          label: 'Kondisi',
          name: 'condition',
          maxLines: 4,
          maxLength: 1000,
        ),
        fieldGap,
        Text('Pemanfaatan: ${requestUseLabel(request.intendedUse)}'),
        if (request.resourceType == 'COMPOSTABLE_FOOD_WASTE')
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('Pemanfaatan tambahan'),
            children: [
              for (final use in const [
                'COMPOSTING',
                'BSF',
                'ANIMAL_FEED',
                'UPCYCLING',
              ])
                if (use != request.intendedUse)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(requestUseLabel(use)),
                    value: _additionalUses.contains(use),
                    onChanged: _submitting
                        ? null
                        : (selected) => setState(() {
                            if (selected == true) {
                              _additionalUses.add(use);
                            } else {
                              _additionalUses.remove(use);
                            }
                          }),
                  ),
            ],
          ),
        sectionGap,
        Text('Jumlah penawaran', style: theme.textTheme.titleLarge),
        fieldGap,
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.large,
          children: [
            _textField(
              controller: _quantityController,
              label: 'Jumlah',
              name: 'quantity',
              hint: 'Sisa ${formatRequestDecimal(remaining)} $unit',
              keyboardType: TextInputType.numberWithOptions(
                decimal: unit == 'kg',
              ),
            ),
            RequestLabeledField(
              label: 'Satuan',
              child: DropdownButtonFormField<String>(
                key: ValueKey(unit),
                initialValue: unit,
                decoration: InputDecoration(
                  isDense: true,
                  disabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.control),
                    borderSide: BorderSide(color: colors.outline),
                  ),
                  constraints: const BoxConstraints(
                    minHeight: requestControlHeight,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.medium,
                    vertical: 10,
                  ),
                ),
                items: [DropdownMenuItem(value: unit, child: Text(unit))],
                onChanged: null,
              ),
            ),
          ],
        ),
        fieldGap,
        if (donateOnly)
          ColoredBox(
            color: requestSelectionColor,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.medium),
              child: Text(
                'Request ini hanya menerima donasi.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.primary,
                ),
              ),
            ),
          )
        else ...[
          RequestLabeledField(
            label: 'Cara berbagi',
            child: DropdownButtonFormField<String>(
              initialValue: _mode,
              decoration: InputDecoration(errorText: _fieldErrors['mode']),
              items: const [
                DropdownMenuItem(value: 'DONATE', child: Text('Donasi')),
                DropdownMenuItem(value: 'SELL', child: Text('Jual')),
              ],
              onChanged: _submitting
                  ? null
                  : (value) {
                      if (value == null) return;
                      setState(() {
                        _mode = value;
                        _fieldErrors.remove('mode');
                        _fieldErrors.remove('unit_price');
                        if (!_requiresRefresh) _submitError = null;
                        if (value == 'DONATE') {
                          _unitPriceController.text = '0.00';
                        }
                      });
                    },
            ),
          ),
          if (_mode == 'SELL') ...[
            fieldGap,
            _textField(
              controller: _unitPriceController,
              label: 'Harga per satuan (Rp)',
              name: 'unit_price',
              hint: maxPrice == null
                  ? null
                  : 'Maksimal ${formatPrice(maxPrice)} / $unit',
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
            ),
          ],
        ],
        sectionGap,
        Text('Lokasi & ketersediaan', style: theme.textTheme.titleLarge),
        fieldGap,
        RequestLocationInput(
          service: widget.requestService,
          label: 'Lokasi resource',
          value: location,
          error: _fieldErrors['location'],
          enabled: !_submitting,
          onChanged: _updateLocation,
        ),
        fieldGap,
        RequestFormPicker(
          label: 'Tersedia sampai',
          placeholder: 'Pilih tanggal dan jam',
          value: _deadline == null ? null : formatRequestDeadline(_deadline!),
          error: _fieldErrors['resource_deadline'],
          onPressed: _submitting ? null : _pickDeadline,
        ),
        fieldGap,
        Text('Lokasi pickup mengikuti alamat di atas.', style: detailStyle),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text('Catatan tambahan (opsional)'),
          children: [
            _textField(
              controller: _storageNotesController,
              label: 'Catatan penyimpanan',
              name: 'storage_notes',
              maxLength: 2000,
              maxLines: 2,
            ),
            fieldGap,
            _textField(
              controller: _allergenNotesController,
              label: 'Informasi alergen',
              name: 'allergen_notes',
              maxLength: 2000,
              maxLines: 2,
            ),
            fieldGap,
            _textField(
              controller: _packagingStatusController,
              label: 'Status kemasan',
              name: 'packaging_status',
              maxLength: 200,
            ),
          ],
        ),
        if (_submitError != null) ...[
          fieldGap,
          Text(
            describeError(_submitError!),
            style: TextStyle(color: colors.error),
          ),
          if (_requiresRefresh)
            TextButton(
              onPressed: _submitting ? null : _loadRequest,
              child: const Text('Muat ulang kebutuhan'),
            ),
          if (_submitError case final ApiException error
              when error.isUnauthenticated)
            TextButton(
              onPressed: _submitting
                  ? null
                  : () async {
                      final viewer = await showRequestSignIn(
                        context,
                        widget.requestService,
                      );
                      if (!mounted || viewer == null) return;
                      await _loadRequest();
                    },
              child: const Text('Masuk kembali'),
            ),
        ],
        const SizedBox(height: 36),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.medium,
          children: [
            FilledButton(
              style: requestButtonSize,
              onPressed:
                  _submitting || _requiresRefresh || !_isOfferable(request)
                  ? null
                  : _submit,
              child: Text(_submitting ? 'Mengajukan…' : 'Ajukan penawaran'),
            ),
            OutlinedButton(
              style: requestSecondaryButton(colors),
              onPressed: _submitting ? null : () => Navigator.pop(context),
              child: const Text('Batal'),
            ),
          ],
        ),
        sectionGap,
        Text(
          'Jumlah bisa diubah sebelum disetujui. Sisa kebutuhan berkurang setelah penawaran diterima.',
          style: detailStyle,
        ),
      ],
    );
  }
}
