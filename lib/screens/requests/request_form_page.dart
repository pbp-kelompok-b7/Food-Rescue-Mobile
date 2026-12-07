import 'package:flutter/material.dart';

import '../../api/api_exception.dart';
import '../../models/request_browse.dart';
import '../../models/request_location.dart';
import '../../services/request_service.dart';
import '../../theme/app_spacing.dart';
import 'request_display.dart';
import 'request_location_page.dart';

class RequestFormPage extends StatefulWidget {
  const RequestFormPage({super.key, required this.service});

  final RequestService service;

  @override
  State<RequestFormPage> createState() => _RequestFormPageState();
}

class _RequestFormPageState extends State<RequestFormPage> {
  final _form = GlobalKey<FormState>();
  final _quantity = TextEditingController();
  final _price = TextEditingController();
  late Future<RequestFilterOptions> _options = widget.service.filterOptions();
  String? _resourceType;
  String? _category;
  String? _intendedUse;
  RequestUnitOption? _unit;
  RequestLocation? _location;
  DateTime? _deadline;
  bool _donateOnly = false;
  bool _saving = false;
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
      _error = null;
    });
    try {
      final price = _decimal(_price.text);
      await widget.service.create(
        resourceType: _resourceType!,
        category: _category!,
        intendedUse: _intendedUse!,
        quantity: _decimal(_quantity.text),
        unit: _unit!.code,
        location: _location!,
        donateOnly: _donateOnly,
        maxUnitPrice: _donateOnly || price.isEmpty ? null : price,
        validUntil: _deadline!,
      );
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.isUnauthenticated
            ? 'Sesi berakhir. Masuk kembali ke Food Rescue, lalu coba lagi.'
            : error.displayMessage;
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _decimal(String value) => value.trim().replaceAll(',', '.');

  String? _validateNumber(String value, {required bool quantity}) {
    final number = _decimal(value);
    if (number.isEmpty) return quantity ? 'Isi jumlah kebutuhan.' : null;
    final parts = number.split('.');
    final decimals = quantity ? (_unit?.decimals ?? 3) : 2;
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
        appBar: AppBar(title: const Text('Buat Request')),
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
              value: _unit?.code,
              items: [
                for (final unit in options.units)
                  (code: unit.code, label: unit.label),
              ],
              onChanged: (code) => setState(() {
                _unit = options.units.firstWhere((unit) => unit.code == code);
              }),
            ),
            gap,
            TextFormField(
              controller: _quantity,
              enabled: !_saving,
              keyboardType: TextInputType.numberWithOptions(
                decimal: _unit?.decimals != 0,
              ),
              decoration: const InputDecoration(labelText: 'Jumlah kebutuhan'),
              validator: (value) =>
                  _validateNumber(value ?? '', quantity: true),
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
                    _validateNumber(value ?? '', quantity: false),
              ),
            const SizedBox(height: AppSpacing.large),
            Text('Lokasi dan batas waktu', style: theme.textTheme.titleLarge),
            gap,
            FormField<RequestLocation>(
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
              validator: (value) =>
                  value == null || !value.isAfter(DateTime.now())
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
              gap,
            ],
            FilledButton(
              onPressed: _saving ? null : _submit,
              child: Text(_saving ? 'Menyimpan…' : 'Simpan Request'),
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
    key: key,
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final item in items)
        DropdownMenuItem(value: item.code, child: Text(item.label)),
    ],
    onChanged: _saving || items.isEmpty ? null : onChanged,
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
