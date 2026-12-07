import 'package:flutter/material.dart';

import '../../models/request_browse.dart';
import '../../services/request_service.dart';
import '../../theme/app_spacing.dart';

class RequestFilterSheet extends StatefulWidget {
  const RequestFilterSheet({
    super.key,
    required this.filters,
    required this.service,
  });

  final RequestFilters filters;
  final RequestService service;

  @override
  State<RequestFilterSheet> createState() => _RequestFilterSheetState();
}

class _RequestFilterSheetState extends State<RequestFilterSheet> {
  late String _resourceType = widget.filters.resourceType;
  late String _category = widget.filters.category;
  late String _intendedUse = widget.filters.intendedUse;
  late String _donateOnly = widget.filters.donateOnly;
  late String _ordering = widget.filters.ordering;
  late Future<RequestFilterOptions> _options = widget.service.filterOptions();

  void _retryOptions() {
    final options = widget.service.filterOptions();
    setState(() {
      _options = options;
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(AppSpacing.pageInset),
        children: [
          Text(
            'Filter kebutuhan',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.large),
          FutureBuilder<RequestFilterOptions>(
            future: _options,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const LinearProgressIndicator(
                  semanticsLabel: 'Memuat pilihan filter',
                );
              }
              if (snapshot.hasError) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Pilihan resource belum dapat dimuat.'),
                    TextButton(
                      onPressed: _retryOptions,
                      child: const Text('Muat pilihan lagi'),
                    ),
                  ],
                );
              }
              final options = snapshot.requireData;
              const packaged = 'PACKAGED_FOOD_SURPLUS';
              return Column(
                children: [
                  _field(
                    'Jenis resource',
                    _resourceType,
                    [
                      (code: '', label: 'Semua jenis'),
                      ...options.resourceTypes,
                    ],
                    (value) {
                      setState(() {
                        _resourceType = value;
                        _category = '';
                        _intendedUse = '';
                      });
                    },
                  ),
                  _field('Kategori', _category, [
                    (code: '', label: 'Semua kategori'),
                    for (final item in options.categories)
                      if (_resourceType.isEmpty ||
                          item.resourceType == _resourceType)
                        (code: item.code, label: item.label),
                  ], (value) => setState(() => _category = value)),
                  _field('Peruntukan', _intendedUse, [
                    (code: '', label: 'Semua peruntukan'),
                    for (final item in options.intendedUses)
                      if (_resourceType.isEmpty ||
                          (_resourceType == packaged) ==
                              (item.code == 'HUMAN_CONSUMPTION'))
                        item,
                  ], (value) => setState(() => _intendedUse = value)),
                ],
              );
            },
          ),
          _field('Preferensi harga', _donateOnly, const [
            (code: '', label: 'Semua preferensi'),
            (code: 'true', label: 'Donasi saja'),
            (code: 'false', label: 'Donasi atau berbayar'),
          ], (value) => setState(() => _donateOnly = value)),
          _field('Urutkan', _ordering, const [
            (code: '-created_at', label: 'Terbaru'),
            (code: 'created_at', label: 'Terlama'),
            (code: 'valid_until', label: 'Batas waktu terdekat'),
            (code: '-valid_until', label: 'Batas waktu terjauh'),
          ], (value) => setState(() => _ordering = value)),
          FilledButton(
            onPressed: () => Navigator.pop(
              context,
              RequestFilters(
                resourceType: _resourceType,
                category: _category,
                intendedUse: _intendedUse,
                donateOnly: _donateOnly,
                ordering: _ordering,
              ),
            ),
            child: const Text('Terapkan filter'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, const RequestFilters()),
            child: const Text('Reset filter'),
          ),
        ],
      ),
    );
  }

  Widget _field(
    String label,
    String value,
    List<RequestFilterOption> options,
    ValueChanged<String> onChanged,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.medium),
      child: DropdownButtonFormField<String>(
        key: ValueKey((label, value)),
        initialValue: options.any((option) => option.code == value)
            ? value
            : options.first.code,
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: [
          for (final option in options)
            DropdownMenuItem(value: option.code, child: Text(option.label)),
        ],
        onChanged: (option) {
          if (option != null) onChanged(option);
        },
      ),
    );
  }
}
