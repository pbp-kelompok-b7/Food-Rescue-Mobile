// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../api/api_client.dart';
import '../../api/api_exception.dart';
import '../../models/request_amount.dart';
import '../../services/reservation_service.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/resource_location_fields.dart';
import 'reservation_detail_page.dart';
import 'reservation_widgets.dart';

class OfferFormPage extends StatefulWidget {
  const OfferFormPage({
    super.key,
    this.requestId,
    this.service,
    this.onNavigate,
  });

  final int? requestId;
  final ReservationService? service;

  final ValueChanged<String>? onNavigate;

  @override
  State<OfferFormPage> createState() => _OfferFormPageState();
}

class _OfferFormPageState extends State<OfferFormPage> {
  late final ReservationService _service =
      widget.service ?? ReservationService(ApiClient());
  final _requestSearchController = TextEditingController();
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
  List<Map<String, dynamic>> _requests = [];
  Object? _loadError;
  Object? _requestListError;
  Object? _submitError;
  Map<String, String> _fieldErrors = {};
  DateTime? _deadline;
  String _mode = 'DONATE';
  bool _loading = false;
  bool _loadingRequests = false;
  bool _hasMoreRequests = false;
  bool _selectingRequest = false;
  bool _submitting = false;
  int _requestPage = 1;
  int? _selectedRequestId;

  @override
  void initState() {
    super.initState();
    final id = widget.requestId;
    if (id != null) {
      _selectedRequestId = id;
      _loadRequest(id);
    } else {
      _selectingRequest = true;
      _loadRequests();
    }
  }

  @override
  void dispose() {
    _requestSearchController.dispose();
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

  Future<void> _loadRequest(int id) async {
    setState(() {
      _loading = true;
      _selectingRequest = false;
      _selectedRequestId = id;
      _loadError = null;
      _submitError = null;
      _request = null;
    });
    try {
      final request = await _service.fetchRequest(id);
      if (mounted) setState(() => _request = request);
    } on ApiException catch (error) {
      if (mounted) setState(() => _loadError = error);
    } on FormatException catch (error) {
      if (mounted) setState(() => _loadError = error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadRequests({bool append = false}) async {
    if (_loadingRequests) return;
    final search = _requestSearchController.text.trim();
    final page = append ? _requestPage + 1 : 1;
    setState(() {
      _loadingRequests = true;
      _requestListError = null;
      if (!append) {
        _requests = [];
        _hasMoreRequests = false;
        _requestPage = 1;
      }
    });
    try {
      final result = await _service.browseRequests(search: search, page: page);
      final rawRequests = result['results'] as List;
      final requests = <Map<String, dynamic>>[];
      for (final item in rawRequests) {
        if (item is! Map<String, dynamic>) {
          throw const FormatException('Unexpected request item response.');
        }
        requests.add(item);
      }
      if (!mounted) return;
      setState(() {
        _requests = append ? [..._requests, ...requests] : requests;
        _requestPage = page;
        _hasMoreRequests = result['next'] != null;
      });
    } on ApiException catch (error) {
      if (mounted) setState(() => _requestListError = error);
    } on FormatException catch (error) {
      if (mounted) setState(() => _requestListError = error);
    } finally {
      if (mounted) setState(() => _loadingRequests = false);
    }
  }

  Future<void> _searchRequests() async {
    final search = _requestSearchController.text.trim();
    if (search.length == 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Masukkan minimal dua karakter.')),
      );
      return;
    }
    await _loadRequests();
  }

  Future<void> _selectRequest(Map<String, dynamic> request) async {
    final id = int.tryParse(request['id']?.toString() ?? '');
    if (id == null || id < 1) {
      setState(
        () => _requestListError = const FormatException(
          'ID request dari server tidak valid.',
        ),
      );
      return;
    }
    await _loadRequest(id);
  }

  Future<void> _chooseAnotherRequest() async {
    setState(() {
      _request = null;
      _selectingRequest = true;
      _selectedRequestId = null;
      _loadError = null;
      _submitError = null;
      _fieldErrors = {};
      _deadline = null;
    });
    await _loadRequests();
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

    final unit = request['unit']?.toString() ?? '';
    final quantity = resourceQuantityAmount(
      _quantityController.text,
      unit: unit,
    );
    final remaining = requestDecimalAmount(
      request['quantity_remaining']?.toString(),
      places: 3,
    );
    if (quantity == null) {
      errors['quantity'] = unit.toLowerCase() == 'kg'
          ? 'Masukkan jumlah lebih dari nol dengan maksimal 3 angka desimal.'
          : 'Masukkan jumlah lebih dari nol dalam bilangan bulat.';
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
      'quantity': requestDecimalInput(_quantityController.text),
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
          builder: (_) => ReservationDetailPage(
            onNavigate: widget.onNavigate,
            id: reservation.id,
            service: _service,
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
        });
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Widget _requestPicker(ThemeData theme) {
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Pilih request', style: theme.textTheme.titleLarge),
        const SizedBox(height: AppSpacing.small),
        Text(
          'Pilih kebutuhan yang masih terbuka untuk membuat penawaran.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.medium),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _requestSearchController,
                enabled: !_loadingRequests,
                onSubmitted: (_) => _searchRequests(),
                decoration: const InputDecoration(
                  labelText: 'Cari request',
                  hintText: 'Contoh: ampas kopi',
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.small),
            IconButton.filled(
              onPressed: _loadingRequests ? null : _searchRequests,
              tooltip: 'Cari',
              icon: _loadingRequests
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.search),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.medium),
        if (_requestListError != null)
          MessageView(
            icon: Icons.cloud_off_outlined,
            message: describeError(_requestListError!),
            onRetry: () => _loadRequests(),
          )
        else if (_loadingRequests && _requests.isEmpty)
          const Padding(
            padding: EdgeInsets.all(AppSpacing.large),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_requests.isEmpty)
          const MessageView(
            icon: Icons.assignment_outlined,
            message: 'Belum ada request terbuka yang menerima penawaran.',
          )
        else ...[
          for (final item in _requests) ...[
            _requestCard(item, theme),
            const SizedBox(height: AppSpacing.small),
          ],
          if (_hasMoreRequests)
            OutlinedButton(
              onPressed: _loadingRequests
                  ? null
                  : () => _loadRequests(append: true),
              child: Text(
                _loadingRequests ? 'Memuat…' : 'Muat request lainnya',
              ),
            ),
        ],
      ],
    );
  }

  Widget _requestCard(Map<String, dynamic> request, ThemeData theme) {
    final location = request['location'];
    final area = location is Map<String, dynamic>
        ? location['area']?.toString()
        : null;
    final owner = request['owner'];
    final ownerName = owner is Map<String, dynamic>
        ? owner['display_name']?.toString()
        : null;
    final quantity = request['quantity_remaining']?.toString() ?? '—';
    final unit = request['unit']?.toString() ?? '';
    final category = request['category']?.toString() ?? 'Resource';
    final resourceType = request['resource_type']?.toString().replaceAll(
      '_',
      ' ',
    );
    final intendedUse = request['intended_use']?.toString().replaceAll(
      '_',
      ' ',
    );
    final maxPrice = request['max_unit_price']?.toString();

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      color: theme.colorScheme.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.control),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: InkWell(
        onTap: _loadingRequests ? null : () => _selectRequest(request),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.medium),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.assignment_outlined, color: theme.colorScheme.primary),
              const SizedBox(width: AppSpacing.medium),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(category, style: theme.textTheme.titleMedium),
                    const SizedBox(height: AppSpacing.extraSmall),
                    Text(
                      [
                        resourceType,
                        intendedUse,
                      ].whereType<String>().join(' · '),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.small),
                    Text('$quantity $unit masih dibutuhkan'),
                    if (area != null && area.isNotEmpty) Text(area),
                    if (ownerName != null) Text('Oleh $ownerName'),
                    if (request['donate_only'] == true)
                      const Text('Hanya menerima donasi.')
                    else if (maxPrice != null)
                      Text('Maks. ${formatPrice(maxPrice)} / $unit'),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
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
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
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
                if (request == null && _selectingRequest) _requestPicker(theme),
                if (request == null && widget.requestId != null && _loading)
                  const Padding(
                    padding: EdgeInsets.all(AppSpacing.large),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                if (_loadError != null) ...[
                  const SizedBox(height: AppSpacing.medium),
                  MessageView(
                    icon: Icons.cloud_off_outlined,
                    message: describeError(_loadError!),
                    onRetry: _selectedRequestId == null
                        ? () => _loadRequests()
                        : () => _loadRequest(_selectedRequestId!),
                  ),
                ],
                if (request != null) ...[
                  const SizedBox(height: AppSpacing.large),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: _submitting ? null : _chooseAnotherRequest,
                      icon: const Icon(Icons.arrow_back),
                      label: const Text('Pilih request lain'),
                    ),
                  ),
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
                            request['category']?.toString() ??
                                'Request resource',
                            style: theme.textTheme.titleLarge,
                          ),
                          const SizedBox(height: AppSpacing.small),
                          Text(
                            '${request['resource_type']} · ${request['intended_use']}',
                          ),
                          Text('$remaining $unit masih dibutuhkan'),
                          if (donateOnly)
                            const Text('Request ini hanya menerima donasi.')
                          else if (maxPrice != null)
                            Text(
                              'Batas harga: ${formatPrice(maxPrice)} / $unit',
                            ),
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
                  Text(
                    'Jumlah & cara berbagi',
                    style: theme.textTheme.titleLarge,
                  ),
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
                        DropdownMenuItem(
                          value: 'DONATE',
                          child: Text('Donasi'),
                        ),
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
                  Text(
                    'Lokasi & ketersediaan',
                    style: theme.textTheme.titleLarge,
                  ),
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
                      padding: const EdgeInsets.only(
                        top: AppSpacing.extraSmall,
                      ),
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
                    label: Text(
                      _submitting ? 'Mengajukan…' : 'Ajukan penawaran',
                    ),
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
        ),
      ),
    );
  }
}
