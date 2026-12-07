import 'package:flutter/material.dart';

import '../../api/api_exception.dart';
import '../../models/request_browse.dart';
import '../../models/request_location.dart';
import '../../models/resource_request.dart';
import '../../services/request_service.dart';
import '../../theme/app_spacing.dart';
import 'request_display.dart';
import 'request_location_page.dart';

class RequestFormPage extends StatefulWidget {
  const RequestFormPage({super.key, required this.service, this.initial});

  final RequestService service;
  final ResourceRequest? initial;

  @override
  State<RequestFormPage> createState() => _RequestFormPageState();
}

class _RequestFormPageState extends State<RequestFormPage> {
  final _form = GlobalKey<FormState>();
  late final _quantity = TextEditingController(
    text: widget.initial == null
        ? null
        : formatRequestDecimal(widget.initial!.quantityNeeded),
  );
  late final _price = TextEditingController(
    text: formatRequestDecimal(widget.initial?.maxUnitPrice ?? ''),
  );
  late Future<RequestFilterOptions> _options = widget.service.filterOptions();
  late String? _resourceType = widget.initial?.resourceType;
  late String? _category = widget.initial?.category;
  late String? _intendedUse = widget.initial?.intendedUse;
  late String? _unit = widget.initial?.unit;
  late RequestLocation? _location = widget.initial?.location;
  late DateTime? _deadline = widget.initial?.validUntil;
  late bool _donateOnly = widget.initial?.donateOnly ?? false;
  bool _saving = false;
  bool _unitConflict = false;
  bool _resourceFieldsLocked = false;
  String? _error;

  @override
  void dispose() {
    _quantity.dispose();
    _price.dispose();
    super.dispose();
  }

  Future<void> _pickLocation(FormFieldState<RequestLocation> field) async {
    final location = await Navigator.of(context).push<RequestLocation>(
      MaterialPageRoute(
        builder: (_) => RequestLocationPage(
          service: widget.service,
          initialLocation: _location,
        ),
      ),
    );
    if (!mounted || location == null) return;
    _location = location;
    field.didChange(location);
  }

  Future<void> _pickDeadline(FormFieldState<DateTime> field) async {
    final now = DateTime.now().toUtc().add(requestWibOffset);
    final suggested =
        _deadline?.add(requestWibOffset) ?? now.add(const Duration(hours: 1));
    final today = DateTime(now.year, now.month, now.day);
    final date = await showDatePicker(
      context: context,
      firstDate: today,
      initialDate: suggested.isBefore(now) ? today : suggested,
      lastDate: DateTime(9999, 12, 31),
    );
    if (!mounted || date == null) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(suggested),
      helpText: 'Pilih jam (WIB)',
    );
    if (!mounted || time == null) return;
    final wallTime = DateTime.utc(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    _deadline = wallTime.subtract(requestWibOffset);
    field.didChange(_deadline);
  }

  Future<void> _submit() async {
    if (_saving || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _unitConflict = false;
      _error = null;
    });
    try {
      final price = _decimal(_price.text);
      final saved = await widget.service.save(
        original: widget.initial,
        resourceType: _resourceType!,
        category: _category!,
        intendedUse: _intendedUse!,
        quantity: _decimal(_quantity.text),
        unit: _unit!,
        location: _location!,
        donateOnly: _donateOnly,
        maxUnitPrice: _donateOnly || price.isEmpty ? null : price,
        validUntil: _deadline!,
      );
      if (!mounted) return;
      if (saved) {
        Navigator.pop(context, true);
      } else {
        setState(() => _error = 'Belum ada perubahan untuk disimpan.');
      }
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        final codes = error.codes;
        _unitConflict = codes.contains('unit_locked');
        if (error.isUnauthenticated) {
          _error =
              'Sesi berakhir. Masuk kembali ke Food Rescue, lalu coba lagi.';
        } else if (_unitConflict) {
          _error = 'Jenis, kategori, peruntukan, dan satuan terkunci karena sudah ada riwayat reservasi.';
        } else if (codes.contains('quantity_floor')) {
          _error = 'Jumlah kebutuhan tidak boleh kurang dari jumlah yang sudah dialokasikan dan terpenuhi.';
        } else {
          _error = error.displayMessage;
        }
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _restoreResourceFields() {
    final initial = widget.initial!;
    setState(() {
      _resourceType = initial.resourceType;
      _category = initial.category;
      _intendedUse = initial.intendedUse;
      _unit = initial.unit;
      _resourceFieldsLocked = true;
      _unitConflict = false;
      _error = null;
    });
  }

  String _decimal(String value) => value.trim().replaceAll(',', '.');

  String? _validateNumber(
    String value, {
    required bool quantity,
    required int decimals,
  }) {
    final number = _decimal(value);
    if (number.isEmpty) return quantity ? 'Isi jumlah kebutuhan.' : null;
    final parts = number.split('.');
    final wholeDigits = quantity ? 12 : 13;
    final digits = RegExp(r'^\d+$');
    if (parts.length > 2 ||
        !parts.every(digits.hasMatch) ||
        parts.first.length > wholeDigits) {
      return 'Masukkan angka yang valid.';
    }
    if (parts.length == 2 && parts.last.length > decimals) {
      return decimals == 0
          ? 'Satuan ini harus memakai bilangan bulat.'
          : 'Maksimal $decimals angka desimal.';
    }
    if (quantity && double.parse(number) <= 0) {
      return 'Jumlah harus lebih dari nol.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.initial == null ? 'Buat Request' : 'Edit Request'),
        ),
        body: SafeArea(
          child: FutureBuilder<RequestFilterOptions>(
            future: _options,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                final error = snapshot.error;
                return ListView(
                  padding: const EdgeInsets.all(AppSpacing.pageInset),
                  children: [
                    Text(
                      error is ApiException
                          ? error.displayMessage
                          : 'Pilihan resource belum dapat dimuat.',
                    ),
                    OutlinedButton(
                      onPressed: () => setState(() {
                        _options = widget.service.filterOptions();
                      }),
                      child: const Text('Coba lagi'),
                    ),
                  ],
                );
              }
              return _buildForm(snapshot.requireData);
            },
          ),
        ),
      ),
    );
  }

  Widget _buildForm(RequestFilterOptions options) {
    final theme = Theme.of(context);
    final quantityDecimals =
        options.units
            .where((unit) => unit.code == _unit)
            .firstOrNull
            ?.decimals ??
        3;
    const gap = SizedBox(height: AppSpacing.medium);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.pageInset),
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Resource', style: theme.textTheme.titleLarge),
            gap,
            _select(
              label: 'Jenis resource',
              value: _resourceType,
              items: options.resourceTypes,
              onChanged: (value) => setState(() {
                _resourceType = value;
                _category = null;
                _intendedUse = null;
              }),
            ),
            gap,
            _select(
              key: ValueKey(('category', _resourceType)),
              label: 'Kategori',
              value: _category,
              items: _resourceType == null
                  ? []
                  : options.categoriesFor(_resourceType!),
              onChanged: (value) => setState(() => _category = value),
            ),
            gap,
            _select(
              key: ValueKey(('intendedUse', _resourceType)),
              label: 'Peruntukan',
              value: _intendedUse,
              items: _resourceType == null
                  ? []
                  : options.intendedUsesFor(_resourceType!),
              onChanged: (value) => setState(() => _intendedUse = value),
            ),
            const SizedBox(height: AppSpacing.large),
            Text('Jumlah dan preferensi', style: theme.textTheme.titleLarge),
            gap,
            _select(
              label: 'Satuan',
              value: _unit,
              items: [
                for (final unit in options.units)
                  (code: unit.code, label: unit.label),
              ],
              onChanged: (code) => setState(() => _unit = code),
            ),
            gap,
            TextFormField(
              controller: _quantity,
              enabled: !_saving,
              keyboardType: TextInputType.numberWithOptions(
                decimal: quantityDecimals != 0,
              ),
              decoration: const InputDecoration(labelText: 'Jumlah kebutuhan'),
              validator: (value) => _validateNumber(
                value ?? '',
                quantity: true,
                decimals: quantityDecimals,
              ),
            ),
            gap,
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Hanya donasi'),
              value: _donateOnly,
              onChanged: _saving
                  ? null
                  : (value) => setState(() => _donateOnly = value),
            ),
            if (!_donateOnly)
              TextFormField(
                controller: _price,
                enabled: !_saving,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Harga maksimal per satuan (opsional)',
                  prefixText: 'Rp ',
                ),
                validator: (value) =>
                    _validateNumber(value ?? '', quantity: false, decimals: 2),
              ),
            const SizedBox(height: AppSpacing.large),
            Text('Lokasi dan batas waktu', style: theme.textTheme.titleLarge),
            gap,
            FormField<RequestLocation>(
              initialValue: _location,
              validator: (value) =>
                  value == null ? 'Pilih lokasi kebutuhan.' : null,
              builder: (field) {
                final location = field.value;
                return _picker(
                  label: 'Lokasi',
                  value: location == null
                      ? null
                      : '${location.label} (${location.area})',
                  error: field.errorText,
                  icon: Icons.place_outlined,
                  onTap: () => _pickLocation(field),
                );
              },
            ),
            gap,
            FormField<DateTime>(
              initialValue: _deadline,
              validator: (value) =>
                  value == null ||
                      (value != widget.initial?.validUntil &&
                          !value.isAfter(DateTime.now()))
                  ? 'Pilih batas waktu yang masih akan datang.'
                  : null,
              builder: (field) => _picker(
                label: 'Batas waktu (WIB)',
                value: field.value == null
                    ? null
                    : formatRequestDeadline(field.value!),
                error: field.errorText,
                icon: Icons.event_outlined,
                onTap: () => _pickDeadline(field),
              ),
            ),
            const SizedBox(height: AppSpacing.large),
            if (_error != null) ...[
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
              if (_unitConflict && widget.initial != null)
                TextButton(
                  onPressed: _restoreResourceFields,
                  child: const Text('Pulihkan pilihan resource'),
                ),
              gap,
            ],
            FilledButton(
              onPressed: _saving ? null : _submit,
              child: Text(
                _saving
                    ? 'Menyimpan…'
                    : widget.initial == null
                    ? 'Simpan Request'
                    : 'Simpan Perubahan',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _select({
    Key? key,
    required String label,
    required String? value,
    required List<RequestFilterOption> items,
    required ValueChanged<String?> onChanged,
  }) => DropdownButtonFormField<String>(
    key: ValueKey((label, key, _resourceFieldsLocked)),
    initialValue: items.any((item) => item.code == value) ? value : null,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final item in items)
        DropdownMenuItem(value: item.code, child: Text(item.label)),
    ],
    onChanged: _saving || _resourceFieldsLocked || items.isEmpty
        ? null
        : onChanged,
    validator: (value) =>
        value == null ? 'Pilih ${label.toLowerCase()}.' : null,
  );

  Widget _picker({
    required String label,
    required String? value,
    required String? error,
    required IconData icon,
    required VoidCallback onTap,
  }) => OutlinedButton.icon(
    style: OutlinedButton.styleFrom(alignment: Alignment.centerLeft),
    onPressed: _saving ? null : onTap,
    icon: Icon(icon),
    label: Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.small),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label),
          if (value != null) Text(value),
          if (error != null)
            Text(
              error,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ],
      ),
    ),
  );
}
