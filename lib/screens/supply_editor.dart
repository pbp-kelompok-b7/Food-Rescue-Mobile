import 'package:flutter/material.dart';

import '../models/request_location.dart';
import 'requests/request_location_page.dart';

import '../data/food_rescue_api.dart';

class SupplyEditor extends StatefulWidget {
  const SupplyEditor({
    super.key,
    required this.api,
    this.existing,
    this.header,
    this.footer,
  });

  final FoodRescueApi api;
  final Json? existing;
  final PreferredSizeWidget? header;
  final Widget? footer;

  @override
  State<SupplyEditor> createState() => _SupplyEditorState();
}

class _SupplyEditorState extends State<SupplyEditor> {
  static const _food = 'PACKAGED_FOOD_SURPLUS';
  final _form = GlobalKey<FormState>();
  final _search = TextEditingController();
  final _text = <String, TextEditingController>{};
  late Future<Json> _reference = widget.api.referenceData();
  late String _type = widget.existing?['resource_type'] as String? ?? _food;
  late String? _category = widget.existing?['category'] as String?;
  late String? _unit = widget.existing?['unit'] as String?;
  late String _mode = widget.existing?['mode'] as String? ?? 'DONATE';
  late Set<String> _uses =
      (widget.existing?['suitability'] as List? ?? const [])
          .cast<String>()
          .toSet();
  late Json? _location = widget.existing?['location'] as Json?;
  late DateTime? _deadline = DateTime.tryParse(
    widget.existing?['available_until']?.toString() ?? '',
  )?.toLocal();
  List<Json> _locations = [];
  bool _saving = false;
  bool _searching = false;
  String? _error;
  String? _locationError;
  Map<String, String> _errors = {};

  TextEditingController _controller(String field) => _text.putIfAbsent(
    field,
    () =>
        TextEditingController(text: widget.existing?[field]?.toString() ?? ''),
  );

  @override
  void dispose() {
    _search.dispose();
    for (final controller in _text.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDeadline() async {
    final today = DateTime.now();
    final initial = _deadline?.isAfter(today) == true ? _deadline! : today;
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateUtils.dateOnly(today),
      lastDate: DateTime(today.year + 10),
    );
    if (!mounted || date == null) return;
    final hour = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (mounted && hour != null) {
      setState(
        () => _deadline = DateTime(
          date.year,
          date.month,
          date.day,
          hour.hour,
          hour.minute,
        ),
      );
    }
  }

  Future<void> _findLocation() async {
    final query = _search.text.trim();
    if (_searching) return;
    if (query.runes.length < 3 || query.runes.length > 200) {
      setState(() => _locationError = 'Masukkan 3–200 karakter.');
      return;
    }
    setState(() {
      _searching = true;
      _locationError = null;
      _locations = [];
    });
    try {
      final results = await widget.api.searchLocations(query);
      if (mounted) {
        setState(() {
          _locations = results;
          if (results.isEmpty) _locationError = 'Lokasi tidak ditemukan.';
        });
      }
    } on ApiFailure catch (error) {
      if (mounted) setState(() => _locationError = error.message);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _enterLocationManually() async {
    final location = await Navigator.of(context).push<RequestLocation>(
      MaterialPageRoute(
        builder: (_) => ManualResourceLocationPage(query: _search.text.trim()),
      ),
    );
    if (!mounted || location == null) return;
    setState(() {
      _location = location.toJson();
      _locations = [];
      _locationError = null;
    });
  }

  Future<void> _submit() async {
    if (_saving || !_form.currentState!.validate()) return;
    final location = _location;
    final date = _deadline;
    if (location == null ||
        date == null ||
        !date.isAfter(DateTime.now()) ||
        (_type != _food && _uses.isEmpty)) {
      setState(
        () => _error = location == null
            ? 'Cari lokasi pickup atau isi secara manual.'
            : date == null || !date.isAfter(DateTime.now())
            ? 'Pilih batas pickup di masa depan.'
            : 'Pilih setidaknya satu pemanfaatan bahan organik.',
      );
      return;
    }
    setState(() {
      _error = null;
      _errors = {};
      _saving = true;
    });
    final payload = <String, dynamic>{
      for (final field in [
        'title',
        'description',
        'quantity_total',
        'condition',
      ])
        field: _controller(field).text.trim(),
      for (final field in [
        'storage_notes',
        'allergen_notes',
        'packaging_status',
      ])
        field: _controller(field).text.trim().isEmpty
            ? null
            : _controller(field).text.trim(),
      'resource_type': _type,
      'category': _category,
      'unit': _unit,
      'mode': _mode,
      'unit_price': _mode == 'SELL'
          ? _controller('unit_price').text.trim()
          : '0.00',
      'suitability': _type == _food ? ['HUMAN_CONSUMPTION'] : _uses.toList(),
      'available_until': date.toUtc().toIso8601String(),
      'location': {
        for (final key in ['label', 'area', 'latitude', 'longitude'])
          key: location[key],
      },
    };
    try {
      final listing = await widget.api.saveListing(
        payload,
        id: widget.existing?['id']?.toString(),
      );
      if (mounted) Navigator.pop(context, listing);
    } on ApiFailure catch (error) {
      if (mounted) {
        setState(() {
          _error = error.message;
          _errors = error.fields;
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _entry(
    String key,
    String label, {
    bool required = true,
    int lines = 1,
    bool decimal = false,
    int? maxLength,
  }) => TextFormField(
    controller: _controller(key),
    maxLength: maxLength,
    maxLines: lines,
    keyboardType: decimal
        ? const TextInputType.numberWithOptions(decimal: true)
        : null,
    decoration: InputDecoration(labelText: label, errorText: _errors[key]),
    validator: (value) {
      final text = value?.trim() ?? '';
      if (required && text.isEmpty) return 'Wajib diisi.';
      if (decimal) {
        final precision = key == 'unit_price' ? 2 : (_unit == 'kg' ? 3 : 0);
        final pattern = precision == 0
            ? r'^\d+$'
            : '^\\d+(?:\\.\\d{1,$precision})?\$';
        final amount = double.tryParse(text);
        if (!RegExp(pattern).hasMatch(text) || amount == null || amount <= 0) {
          return 'Masukkan angka positif dengan presisi yang sesuai.';
        }
      }
      return null;
    },
  );

  Widget _choice(String label, bool selected, VoidCallback onTap) =>
      OutlinedButton(
        style: OutlinedButton.styleFrom(
          alignment: Alignment.centerLeft,
          backgroundColor: selected
              ? Theme.of(context).colorScheme.primary
              : null,
          foregroundColor: selected ? Colors.white : null,
        ),
        onPressed: onTap,
        child: Row(
          children: [
            Expanded(child: Text(label)),
            if (selected) const Icon(Icons.check, size: 18),
          ],
        ),
      );

  Widget _select(
    String field,
    String label,
    String? selection,
    List<Json> options,
    ValueChanged<String?> onChanged,
  ) => DropdownButtonFormField<String>(
    key: ValueKey('$field:${options.map((item) => item['code']).join(',')}'),
    isExpanded: true,
    initialValue: options.any((item) => item['code'] == selection)
        ? selection
        : null,
    decoration: InputDecoration(labelText: label, errorText: _errors[field]),
    validator: (value) => value == null ? 'Pilih salah satu.' : null,
    items: [
      for (final item in options)
        DropdownMenuItem(
          value: item['code'] as String,
          child: Text(item['label'] as String),
        ),
    ],
    onChanged: onChanged,
  );

  @override
  Widget build(BuildContext context) {
    final title = widget.existing == null ? 'Bagikan resource' : 'Edit supply';
    final theme = Theme.of(context);
    return Scaffold(
      appBar: widget.header ?? AppBar(title: const Text('food rescue')),
      body: SafeArea(
        child: FutureBuilder<Json>(
          future: _reference,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Pilihan resource tidak dapat dimuat.'),
                    TextButton(
                      onPressed: () => setState(() {
                        _reference = widget.api.referenceData();
                      }),
                      child: const Text('Coba lagi'),
                    ),
                  ],
                ),
              );
            }
            List<Json> options(String key) =>
                (snapshot.data![key] as List).cast<Json>();
            final categories = options('categories')
                .where((item) => item['resource_type'] == _type)
                .toList();
            return Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text(
                    'SUPPLY / BUAT RESOURCE',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(title, style: theme.textTheme.headlineLarge),
                  const Text(
                    'Isi informasi utama dulu dan lengkapi detail untuk penerima.',
                  ),
                  const SizedBox(height: 16),
                  Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        spacing: 12,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            '01  Resource',
                            style: theme.textTheme.titleLarge,
                          ),
                          _entry('title', 'Nama resource', maxLength: 200),
                          _entry('description', 'Deskripsi', lines: 3),
                          const Text('Jenis resource'),
                          for (final (code, label) in [
                            (_food, 'Makanan kemasan'),
                            ('COMPOSTABLE_FOOD_WASTE', 'Sisa organik'),
                          ])
                            _choice(
                              label,
                              _type == code,
                              () => setState(() {
                                if (_type == code) return;
                                _type = code;
                                _category = null;
                                _uses = {};
                              }),
                            ),
                          _select(
                            'category',
                            'Kategori',
                            _category,
                            categories,
                            (value) => setState(() => _category = value),
                          ),
                          if (_type != _food)
                            for (final option in options('suitabilities').where(
                              (item) => item['code'] != 'HUMAN_CONSUMPTION',
                            ))
                              CheckboxListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(option['label'] as String),
                                value: _uses.contains(option['code']),
                                onChanged: (value) => setState(() {
                                  final code = option['code'] as String;
                                  if (value == true) {
                                    _uses.add(code);
                                  } else {
                                    _uses.remove(code);
                                  }
                                }),
                              ),
                          Text(
                            '02  Jumlah & cara berbagi',
                            style: theme.textTheme.titleLarge,
                          ),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: _entry(
                                  'quantity_total',
                                  'Jumlah',
                                  decimal: true,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _select(
                                  'unit',
                                  'Satuan',
                                  _unit,
                                  options('units'),
                                  (value) => setState(() => _unit = value),
                                ),
                              ),
                            ],
                          ),
                          const Text('Cara berbagi'),
                          Row(
                            children: [
                              Expanded(
                                child: _choice(
                                  'Donasi',
                                  _mode == 'DONATE',
                                  () => setState(() => _mode = 'DONATE'),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _choice(
                                  'Jual',
                                  _mode == 'SELL',
                                  () => setState(() => _mode = 'SELL'),
                                ),
                              ),
                            ],
                          ),
                          if (_mode == 'SELL')
                            _entry(
                              'unit_price',
                              'Harga per unit (Rp)',
                              decimal: true,
                            ),
                          Text(
                            '03  Kondisi & pickup',
                            style: theme.textTheme.titleLarge,
                          ),
                          _entry('condition', 'Kondisi', lines: 2),
                          OutlinedButton.icon(
                            onPressed: _pickDeadline,
                            icon: const Icon(Icons.event_outlined),
                            label: Text(
                              _deadline == null
                                  ? 'Pilih batas pickup'
                                  : '${MaterialLocalizations.of(context).formatFullDate(_deadline!)} · ${TimeOfDay.fromDateTime(_deadline!).format(context)}',
                            ),
                          ),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _search,
                                  onSubmitted: (_) => _findLocation(),
                                  decoration: InputDecoration(
                                    labelText: 'Lokasi pickup',
                                    hintText:
                                        'Cari nama jalan, tempat, atau area',
                                    errorText: _locationError,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              FilledButton(
                                onPressed: _searching ? null : _findLocation,
                                child: Text(_searching ? 'Mencari…' : 'Cari'),
                              ),
                            ],
                          ),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton(
                              onPressed: _saving || _searching
                                  ? null
                                  : _enterLocationManually,
                              child: const Text('Isi lokasi manual'),
                            ),
                          ),
                          if (_location != null)
                            Text('Lokasi terpilih: ${_location!['label']}'),
                          for (final item in _locations)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(item['label'].toString()),
                              subtitle: Text(
                                '${item['area']} · ${item['attribution'] ?? 'OpenStreetMap'}',
                              ),
                              trailing: const Icon(
                                Icons.add_location_alt_outlined,
                              ),
                              onTap: () => setState(() {
                                _location = item;
                                _locations = [];
                              }),
                            ),
                          ExpansionTile(
                            tilePadding: EdgeInsets.zero,
                            title: const Text('Detail tambahan (opsional)'),
                            children: [
                              _entry(
                                'packaging_status',
                                'Kemasan',
                                required: false,
                              ),
                              const SizedBox(height: 8),
                              _entry(
                                'storage_notes',
                                'Catatan penyimpanan',
                                required: false,
                              ),
                              const SizedBox(height: 8),
                              _entry(
                                'allergen_notes',
                                'Catatan alergen',
                                required: false,
                              ),
                            ],
                          ),
                          if (_error != null)
                            Text(
                              _error!,
                              style: TextStyle(color: theme.colorScheme.error),
                            ),
                          if (_errors.isNotEmpty)
                            Text(
                              _errors.values.toSet().join('\n'),
                              style: TextStyle(color: theme.colorScheme.error),
                            ),
                          FilledButton(
                            onPressed: _saving ? null : _submit,
                            child: Text(
                              _saving
                                  ? 'Menyimpan…'
                                  : widget.existing == null
                                  ? 'Terbitkan supply'
                                  : 'Simpan perubahan',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  ?widget.footer,
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
