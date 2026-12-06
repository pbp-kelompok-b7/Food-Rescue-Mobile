// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../api/api_client.dart';
import '../../api/api_exception.dart';
import '../../services/reservation_service.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/resource_location_fields.dart';
import 'reservation_detail_page.dart';
import 'reservation_widgets.dart';

class OfferFormPage extends StatefulWidget {
  const OfferFormPage({super.key, this.requestId, this.service});

  final int? requestId;
  final ReservationService? service;

  @override
  State<OfferFormPage> createState() => _OfferFormPageState();
}

class _OfferFormPageState extends State<OfferFormPage> {
  late final ReservationService _service =
      widget.service ?? ReservationService(ApiClient());
  final _requestIdController = TextEditingController();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _conditionController = TextEditingController();
  final _quantityController = TextEditingController();
  final _unitPriceController = TextEditingController();
  final _locationLabelController = TextEditingController();
  final _areaController = TextEditingController();
  final _latitudeController = TextEditingController();
  final _longitudeController = TextEditingController();
  final _storageNotesController = TextEditingController();
  final _allergenNotesController = TextEditingController();
  final _packagingStatusController = TextEditingController();

  Map<String, dynamic>? _request;
  Object? _loadError;
  Object? _submitError;
  Map<String, String> _fieldErrors = {};
  DateTime? _deadline;
  String _mode = 'DONATE';
  bool _loading = false;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final id = widget.requestId;
    if (id != null) {
      _requestIdController.text = id.toString();
      _loadRequest(id);
    }
  }

  @override
  void dispose() {
    _requestIdController.dispose();
    _titleController.dispose();
    _descriptionController.dispose();
    _conditionController.dispose();
    _quantityController.dispose();
    _unitPriceController.dispose();
    _locationLabelController.dispose();
    _areaController.dispose();
    _latitudeController.dispose();
    _longitudeController.dispose();
    _storageNotesController.dispose();
    _allergenNotesController.dispose();
    _packagingStatusController.dispose();
    super.dispose();
  }

  Future<void> _loadRequest([int? requestedId]) async {
    final id = requestedId ?? int.tryParse(_requestIdController.text.trim());
    if (id == null || id < 1) {
      setState(() {
        _request = null;
        _loadError = const FormatException('Masukkan ID request yang valid.');
      });
      return;
    }

    setState(() {
      _loading = true;
      _loadError = null;
      _submitError = null;
      _request = null;
    });
    try {
      final request = await _service.fetchRequest(id);
      if (mounted) setState(() => _request = request);
    } on ApiException catch (error) {
      if (mounted) setState(() => _loadError = error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  bool _isOfferable(Map<String, dynamic> request) {
    final remaining = double.tryParse(
      request['quantity_remaining']?.toString() ?? '',
    );
    final validUntil = DateTime.tryParse(
      request['valid_until']?.toString() ?? '',
    );
    return request['status'] == 'OPEN' &&
        request['archived_at'] == null &&
        remaining != null &&
        remaining > 0 &&
        validUntil != null &&
        validUntil.isAfter(DateTime.now());
  }

  Future<void> _pickDeadline() async {
    final now = DateTime.now();
    final initial = _deadline ?? now.add(const Duration(days: 1));
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 10),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null || !mounted) return;
    setState(() {
      _deadline = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
      _fieldErrors.remove('resource_deadline');
      _submitError = null;
    });
  }

  Map<String, String> _validate(Map<String, dynamic> request) {
    final errors = <String, String>{};
    void requiredText(String key, String value, int maxLength) {
      if (value.trim().isEmpty) {
        errors[key] = 'Wajib diisi.';
      } else if (value.trim().length > maxLength) {
        errors[key] = 'Maksimal $maxLength karakter.';
      }
    }

    requiredText('title', _titleController.text, 200);
    requiredText('description', _descriptionController.text, 5000);
    requiredText('condition', _conditionController.text, 1000);

    final quantity = double.tryParse(_quantityController.text.trim());
    final remaining = double.tryParse(
      request['quantity_remaining']?.toString() ?? '',
    );
    if (quantity == null || !quantity.isFinite || quantity <= 0) {
      errors['quantity'] = 'Masukkan jumlah lebih dari nol.';
    } else if (remaining != null && quantity > remaining) {
      errors['quantity'] = 'Jumlah melebihi sisa kebutuhan request.';
    }

    final donateOnly = request['donate_only'] == true;
    if (_mode == 'SELL' && donateOnly) {
      errors['mode'] = 'Request ini hanya menerima donasi.';
    }
    if (_mode == 'SELL') {
      final price = double.tryParse(_unitPriceController.text.trim());
      final maximum = double.tryParse(
        request['max_unit_price']?.toString() ?? '',
      );
      if (price == null || !price.isFinite || price <= 0) {
        errors['unit_price'] = 'Harga jual harus lebih dari nol.';
      } else if (maximum != null && price > maximum) {
        errors['unit_price'] =
            'Harga melebihi batas ${formatPrice(maximum.toString())}.';
      }
    }

    if (_deadline == null || !_deadline!.isAfter(DateTime.now())) {
      errors['resource_deadline'] = 'Pilih batas ketersediaan di masa depan.';
    }

    final label = _locationLabelController.text.trim();
    final area = _areaController.text.trim();
    final latitude = double.tryParse(_latitudeController.text.trim());
    final longitude = double.tryParse(_longitudeController.text.trim());
    if (label.isEmpty ||
        label.length > 300 ||
        area.isEmpty ||
        area.length > 100 ||
        latitude == null ||
        !latitude.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        longitude == null ||
        !longitude.isFinite ||
        longitude < -180 ||
        longitude > 180) {
      errors['location'] = 'Isi lokasi dan koordinat yang valid.';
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
    if (request == null || _submitting || !_isOfferable(request)) return;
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

    final mode = request['donate_only'] == true ? 'DONATE' : _mode;
    final location = <String, dynamic>{
      'label': _locationLabelController.text.trim(),
      'area': _areaController.text.trim(),
      'latitude': double.parse(_latitudeController.text.trim()),
      'longitude': double.parse(_longitudeController.text.trim()),
    };
    final payload = <String, dynamic>{
      'resource_type': request['resource_type'],
      'title': _titleController.text.trim(),
      'category': request['category'],
      'description': _descriptionController.text.trim(),
      'unit': request['unit'],
      'mode': mode,
      'unit_price': mode == 'DONATE'
          ? '0.00'
          : _unitPriceController.text.trim(),
      'condition': _conditionController.text.trim(),
      'suitability': [request['intended_use']],
      'location': location,
      'storage_notes': _storageNotesController.text.trim().isEmpty
          ? null
          : _storageNotesController.text.trim(),
      'allergen_notes': _allergenNotesController.text.trim().isEmpty
          ? null
          : _allergenNotesController.text.trim(),
      'packaging_status': _packagingStatusController.text.trim().isEmpty
          ? null
          : _packagingStatusController.text.trim(),
      'quantity': _quantityController.text.trim(),
      'resource_deadline': _deadline!.toUtc().toIso8601String(),
    };

    setState(() {
      _submitting = true;
      _fieldErrors = {};
      _submitError = null;
    });
    try {
      final reservation = await _service.offerToRequest(
        requestId: request['id'] as int,
        body: payload,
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
        });
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Widget _textField({
    required TextEditingController controller,
    required String label,
    String? name,
    String? hint,
    String? error,
    int maxLines = 1,
    int? maxLength,
    TextInputType? keyboardType,
  }) {
    return TextField(
      controller: controller,
      enabled: !_submitting,
      maxLines: maxLines,
      maxLength: maxLength,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        errorText: error,
      ),
      onChanged: (_) {
        if (_submitError != null ||
            (name != null && _fieldErrors[name] != null)) {
          setState(() {
            _submitError = null;
            if (name != null) _fieldErrors.remove(name);
          });
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final request = _request;
    final remaining = request?['quantity_remaining']?.toString() ?? '—';
    final unit = request?['unit']?.toString() ?? '';
    final maxPrice = request?['max_unit_price']?.toString();
    final donateOnly = request?['donate_only'] == true;
    final offerable = request != null && _isOfferable(request);

    return Scaffold(
      appBar: AppBar(title: const Text('Tawarkan resource')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.pageInset),
          children: [
            Text(
              'REQUEST / TAWARKAN RESOURCE',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: AppSpacing.small),
            Text('Buat penawaran', style: theme.textTheme.headlineMedium),
            const SizedBox(height: AppSpacing.small),
            Text(
              'Detail jenis resource, kategori, satuan, dan peruntukan akan '
              'mengikuti request dan diverifikasi oleh server.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.large),
            TextField(
              controller: _requestIdController,
              enabled: widget.requestId == null && !_loading,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'ID request',
                hintText: 'Contoh: 8',
              ),
              onChanged: (_) {
                if (_request != null || _loadError != null) {
                  setState(() {
                    _request = null;
                    _loadError = null;
                  });
                }
              },
            ),
            const SizedBox(height: AppSpacing.small),
            OutlinedButton.icon(
              onPressed: _loading ? null : () => _loadRequest(),
              icon: _loading
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.search),
              label: Text(_loading ? 'Memuat request…' : 'Muat request'),
            ),
            if (_loadError != null) ...[
              const SizedBox(height: AppSpacing.medium),
              MessageView(
                icon: Icons.cloud_off_outlined,
                message: describeError(_loadError!),
                onRetry: () => _loadRequest(),
              ),
            ],
            if (request != null) ...[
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
                        'RQ-${(request['id'] as int).toString().padLeft(3, '0')}',
                        style: theme.textTheme.titleLarge,
                      ),
                      const SizedBox(height: AppSpacing.small),
                      Text(
                        '${request['resource_type']} · ${request['category']}',
                      ),
                      Text('$remaining $unit masih dibutuhkan'),
                      if (donateOnly)
                        const Text('Request ini hanya menerima donasi.')
                      else if (maxPrice != null)
                        Text('Batas harga: ${formatPrice(maxPrice)} / $unit'),
                    ],
                  ),
                ),
              ),
              if (!offerable) ...[
                const SizedBox(height: AppSpacing.medium),
                Text(
                  'Request ini tidak sedang menerima penawaran.',
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ],
              const SizedBox(height: AppSpacing.large),
              Text(
                'Resource yang ditawarkan',
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.medium),
              _textField(
                controller: _titleController,
                label: 'Nama resource',
                name: 'title',
                hint: 'Contoh: Ampas kopi dari kedai',
                error: _fieldErrors['title'],
                maxLength: 200,
              ),
              const SizedBox(height: AppSpacing.small),
              _textField(
                controller: _descriptionController,
                label: 'Deskripsi',
                name: 'description',
                error: _fieldErrors['description'],
                maxLines: 3,
                maxLength: 5000,
              ),
              const SizedBox(height: AppSpacing.small),
              _textField(
                controller: _conditionController,
                label: 'Kondisi',
                name: 'condition',
                error: _fieldErrors['condition'],
                maxLines: 2,
                maxLength: 1000,
              ),
              const SizedBox(height: AppSpacing.large),
              Text('Jumlah & cara berbagi', style: theme.textTheme.titleLarge),
              const SizedBox(height: AppSpacing.medium),
              _textField(
                controller: _quantityController,
                label: 'Jumlah ($unit)',
                name: 'quantity',
                hint: 'Sisa kebutuhan: $remaining $unit',
                error: _fieldErrors['quantity'],
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
              ),
              const SizedBox(height: AppSpacing.small),
              if (donateOnly)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(AppSpacing.medium),
                    child: Text('Request ini hanya menerima donasi.'),
                  ),
                )
              else
                DropdownButtonFormField<String>(
                  initialValue: _mode,
                  decoration: InputDecoration(
                    labelText: 'Cara berbagi',
                    errorText: _fieldErrors['mode'],
                  ),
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
                            _submitError = null;
                            if (value == 'DONATE') {
                              _unitPriceController.text = '0.00';
                            }
                          });
                        },
                ),
              if (!donateOnly && _mode == 'SELL') ...[
                const SizedBox(height: AppSpacing.small),
                _textField(
                  controller: _unitPriceController,
                  label: 'Harga per satuan (Rp)',
                  name: 'unit_price',
                  hint: maxPrice == null
                      ? null
                      : 'Maksimal ${formatPrice(maxPrice)} / $unit',
                  error: _fieldErrors['unit_price'],
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.large),
              Text('Lokasi & ketersediaan', style: theme.textTheme.titleLarge),
              const SizedBox(height: AppSpacing.medium),
              ResourceLocationFields(
                labelController: _locationLabelController,
                areaController: _areaController,
                latitudeController: _latitudeController,
                longitudeController: _longitudeController,
                errors: _fieldErrors,
                enabled: !_submitting,
              ),
              const SizedBox(height: AppSpacing.small),
              OutlinedButton.icon(
                onPressed: _submitting ? null : _pickDeadline,
                icon: const Icon(Icons.calendar_month_outlined),
                label: Text(
                  _deadline == null
                      ? 'Pilih batas ketersediaan'
                      : 'Tersedia sampai ${formatDateTime(_deadline)}',
                ),
              ),
              if (_fieldErrors['resource_deadline'] != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.extraSmall),
                  child: Text(
                    _fieldErrors['resource_deadline']!,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
              const SizedBox(height: AppSpacing.medium),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text('Catatan tambahan (opsional)'),
                children: [
                  _textField(
                    controller: _storageNotesController,
                    label: 'Catatan penyimpanan',
                    name: 'storage_notes',
                    error: _fieldErrors['storage_notes'],
                    maxLength: 2000,
                    maxLines: 2,
                  ),
                  const SizedBox(height: AppSpacing.small),
                  _textField(
                    controller: _allergenNotesController,
                    label: 'Informasi alergen',
                    name: 'allergen_notes',
                    error: _fieldErrors['allergen_notes'],
                    maxLength: 2000,
                    maxLines: 2,
                  ),
                  const SizedBox(height: AppSpacing.small),
                  _textField(
                    controller: _packagingStatusController,
                    label: 'Status kemasan',
                    name: 'packaging_status',
                    error: _fieldErrors['packaging_status'],
                    maxLength: 200,
                  ),
                ],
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
                onPressed: _submitting || !offerable ? null : _submit,
                icon: _submitting
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.volunteer_activism_outlined),
                label: Text(_submitting ? 'Mengajukan…' : 'Ajukan penawaran'),
              ),
              const SizedBox(height: AppSpacing.small),
              Text(
                'Penawaran menunggu persetujuan receiver. Jumlah dan syarat '
                'akan diperiksa kembali oleh server.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
