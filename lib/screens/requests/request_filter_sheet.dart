import 'package:flutter/material.dart';

import '../../models/request_browse.dart';
import '../../services/request_service.dart';
import '../../theme/app_spacing.dart';
import 'request_display.dart';
import 'request_form_controls.dart';

typedef RequestFilterSelection = ({RequestFilters filters, String area});

class RequestFilterSheet extends StatefulWidget {
  const RequestFilterSheet({
    super.key,
    required this.filters,
    required this.area,
    required this.service,
    this.mine = false,
  });

  final RequestFilters filters;
  final String area;
  final RequestService service;
  final bool mine;

  @override
  State<RequestFilterSheet> createState() => _RequestFilterSheetState();
}

class _RequestFilterSheetState extends State<RequestFilterSheet> {
  late final _area = TextEditingController(text: widget.area);
  late String _resourceType = widget.filters.resourceType;
  late String _category = widget.filters.category;
  late String _intendedUse = widget.filters.intendedUse;
  late String _donateOnly = widget.filters.donateOnly;
  late String _status = widget.filters.status;
  late String _ordering = widget.filters.ordering;
  late Future<RequestFilterOptions> _options = widget.service.filterOptions();

  @override
  void dispose() {
    _area.dispose();
    super.dispose();
  }

  void _retryOptions() {
    final options = widget.service.filterOptions();
    setState(() {
      _options = options;
    });
  }

  void _apply(RequestFilterSelection selection) {
    Navigator.pop(context, selection);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.medium,
      children: [
        Text('Filter kebutuhan', style: theme.textTheme.titleLarge),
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
            return _field(
              'Jenis resource',
              _resourceType,
              [
                (code: '', label: 'Semua jenis'),
                for (final option in options.resourceTypes)
                  (
                    code: option.code,
                    label:
                        requestResourceTypeLabel(option.code) ?? option.label,
                  ),
              ],
              (value) => setState(() {
                _resourceType = value;
                _category = '';
                _intendedUse = '';
              }),
            );
          },
        ),
        _field('Preferensi harga', _donateOnly, const [
          (code: '', label: 'Semua preferensi'),
          (code: 'true', label: 'Donasi saja'),
          (code: 'false', label: 'Donasi atau berbayar'),
        ], (value) => setState(() => _donateOnly = value)),
        if (widget.mine)
          _field('Status', _status, [
            (code: '', label: 'Semua status'),
            for (final code in requestStatusCodes)
              (code: code, label: requestStatusName(code)),
          ], (value) => setState(() => _status = value)),
        FilledButton(
          style: requestButtonSize,
          onPressed: () => _apply((
            filters: RequestFilters(
              resourceType: _resourceType,
              category: _category,
              intendedUse: _intendedUse,
              donateOnly: _donateOnly,
              status: _status,
              ordering: _ordering,
            ),
            area: _area.text.trim(),
          )),
          child: const Text('Terapkan filter'),
        ),
        OutlinedButton(
          style: requestSecondaryButton(colors),
          onPressed: () => _apply((filters: const RequestFilters(), area: '')),
          child: const Text('Reset'),
        ),
        ExpansionTile(
          initiallyExpanded:
              widget.area.isNotEmpty ||
              _category.isNotEmpty ||
              _intendedUse.isNotEmpty ||
              _ordering != '-created_at',
          tilePadding: EdgeInsets.zero,
          visualDensity: VisualDensity.compact,
          shape: const Border(),
          title: const Text('Filter lainnya'),
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.medium),
              child: RequestLabeledField(
                label: 'Area',
                child: TextField(
                  controller: _area,
                  maxLength: 100,
                  decoration: const InputDecoration(
                    hintText: 'Kota atau area',
                    counterText: '',
                  ),
                ),
              ),
            ),
            FutureBuilder<RequestFilterOptions>(
              future: _options,
              builder: (context, snapshot) {
                final options = snapshot.data;
                if (options == null) return const SizedBox.shrink();
                return Column(
                  spacing: AppSpacing.medium,
                  children: [
                    _field('Kategori', _category, [
                      (code: '', label: 'Semua kategori'),
                      ...options.categoriesFor(_resourceType),
                    ], (value) => setState(() => _category = value)),
                    _field('Peruntukan', _intendedUse, [
                      (code: '', label: 'Semua peruntukan'),
                      ...options.intendedUsesFor(_resourceType),
                    ], (value) => setState(() => _intendedUse = value)),
                  ],
                );
              },
            ),
            const SizedBox(height: AppSpacing.medium),
            _field('Urutkan', _ordering, const [
              (code: '-created_at', label: 'Terbaru'),
              (code: 'created_at', label: 'Terlama'),
              (code: 'valid_until', label: 'Batas waktu terdekat'),
              (code: '-valid_until', label: 'Batas waktu terjauh'),
            ], (value) => setState(() => _ordering = value)),
          ],
        ),
        OutlinedButton(
          style: requestSecondaryButton(colors),
          onPressed: () => Navigator.pop(context),
          child: const Text('Tutup'),
        ),
      ],
    );

    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(AppSpacing.pageInset),
        children: [content],
      ),
    );
  }

  Widget _field(
    String label,
    String value,
    List<RequestFilterOption> options,
    ValueChanged<String> onChanged,
  ) => RequestLabeledField(
    label: label,
    child: DropdownButtonFormField<String>(
      key: ValueKey((label, value)),
      initialValue: options.any((option) => option.code == value)
          ? value
          : options.first.code,
      isExpanded: true,
      decoration: const InputDecoration(
        isDense: true,
        constraints: BoxConstraints(minHeight: requestControlHeight),
        contentPadding: EdgeInsets.symmetric(
          horizontal: AppSpacing.medium,
          vertical: 10,
        ),
      ),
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
