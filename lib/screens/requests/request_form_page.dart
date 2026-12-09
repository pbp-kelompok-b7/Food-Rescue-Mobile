import 'package:flutter/material.dart';

import '../../api/api_exception.dart';
import '../../models/request_amount.dart';
import '../../models/request_browse.dart';
import '../../models/request_location.dart';
import '../../models/resource_request.dart';
import '../../services/request_service.dart';
import '../../theme/app_spacing.dart';
import 'request_app_bar.dart';
import 'request_display.dart';
import 'request_form_controls.dart';
import 'request_location_page.dart';
import 'request_sign_in_page.dart';

enum _PricePreference {
  donation('Donasi saja'),
  capped('Batas harga'),
  unlimited('Tanpa batas');

  const _PricePreference(this.label);

  final String label;
}

class RequestFormPage extends StatefulWidget {
  const RequestFormPage({
    super.key,
    required this.service,
    this.initial,
    this.chrome,
  });

  final RequestService service;
  final ResourceRequest? initial;
  final RequestPageChrome? chrome;

  @override
  State<RequestFormPage> createState() => _RequestFormPageState();
}

class _RequestFormPageState extends State<RequestFormPage> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.initial?.title ?? '');
  late final _description = TextEditingController(
    text: widget.initial?.description ?? '',
  );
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
  late _PricePreference _pricePreference = widget.initial?.donateOnly == true
      ? _PricePreference.donation
      : widget.initial?.maxUnitPrice != null
      ? _PricePreference.capped
      : _PricePreference.unlimited;
  bool _saving = false;
  bool _unitConflict = false;
  bool _resourceFieldsLocked = false;
  bool _sessionExpired = false;
  String? _quantityError;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _quantity.dispose();
    _price.dispose();
    super.dispose();
  }

  Future<void> _pickDeadline(FormFieldState<DateTime> field) async {
    final deadline = await pickRequestDeadline(context, _deadline);
    if (!mounted || deadline == null) return;
    _deadline = deadline;
    field.didChange(deadline);
  }

  Future<void> _submit() async {
    if (_saving || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _unitConflict = false;
      _sessionExpired = false;
      _quantityError = null;
      _error = null;
    });
    try {
      final price = _decimal(_price.text);
      final saved = await widget.service.save(
        original: widget.initial,
        title: _title.text,
        description: _description.text,
        resourceType: _resourceType!,
        category: _category!,
        intendedUse: _intendedUse!,
        quantity: _decimal(_quantity.text),
        unit: _unit!,
        location: _location!,
        donateOnly: _pricePreference == _PricePreference.donation,
        maxUnitPrice: _pricePreference == _PricePreference.capped
            ? price
            : null,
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
        _sessionExpired = error.isUnauthenticated;
        if (error.isUnauthenticated) {
          _error =
              'Sesi berakhir. Masuk kembali ke Food Rescue, lalu coba lagi.';
        } else if (_unitConflict) {
          _error = 'Jenis, kategori, peruntukan, dan satuan terkunci karena sudah ada riwayat reservasi.';
        } else if (codes.contains('quantity_floor')) {
          _quantityError = 'Jumlah kebutuhan tidak boleh kurang dari jumlah yang sudah dialokasikan dan diterima.';
          _error = _quantityError;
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

  String _decimal(String value) => requestDecimalInput(value);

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
        backgroundColor: requestPageColor,
        appBar: _saving
            ? requestAppBar(context)
            : widget.chrome?.appBar(context) ?? requestAppBar(context),
        body: RequestPageBody(
          child: FutureBuilder<RequestFilterOptions>(
            future: _options,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return ListView(
                  padding: requestFormPadding,
                  children: const [
                    RequestBackButton(),
                    SizedBox(height: AppSpacing.extraLarge),
                    Center(child: CircularProgressIndicator()),
                  ],
                );
              }
              if (snapshot.hasError) {
                final error = snapshot.error;
                return ListView(
                  padding: requestFormPadding,
                  children: [
                    const RequestBackButton(),
                    const SizedBox(height: AppSpacing.large),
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
    final editing = widget.initial != null;
    return SingleChildScrollView(
      padding: requestFormPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const RequestBackButton(),
          const SizedBox(height: AppSpacing.pageInset),
          RequestFormHeading(
            caption: editing
                ? 'REQUEST / EDIT REQUEST'
                : 'REQUEST / BUAT REQUEST',
            title: editing ? 'Perbarui kebutuhanmu.' : 'Lagi butuh apa?',
            description: 'Jelaskan kebutuhan resource-mu.',
          ),
          const SizedBox(height: AppSpacing.large),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.large),
              child: _formFields(options),
            ),
          ),
          if (widget.chrome case final chrome?) ...[
            const SizedBox(height: AppSpacing.extraLarge),
            IgnorePointer(ignoring: _saving, child: chrome.footer(context)),
          ],
        ],
      ),
    );
  }

  Widget _formFields(RequestFilterOptions options) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final quantityDecimals =
        options.units
            .where((unit) => unit.code == _unit)
            .firstOrNull
            ?.decimals ??
        3;
    const gap = SizedBox(height: AppSpacing.large);
    const sectionGap = SizedBox(height: 28);

    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RequestLabeledField(
            label: 'Judul request',
            child: TextFormField(
              key: const ValueKey('request-title'),
              controller: _title,
              enabled: !_saving,
              maxLength: 160,
              decoration: _formInput.copyWith(
                hintText: 'Contoh: Ampas kopi untuk kebun komunitas',
              ),
              validator: (value) =>
                  (widget.initial == null || widget.initial?.title != null) &&
                      (value == null || value.trim().isEmpty)
                  ? 'Isi judul request.'
                  : null,
            ),
          ),
          gap,
          RequestLabeledField(
            label: 'Deskripsi kebutuhan',
            child: TextFormField(
              key: const ValueKey('request-description'),
              controller: _description,
              enabled: !_saving,
              minLines: 3,
              maxLines: 5,
              decoration: _formInput.copyWith(
                hintText:
                    'Jelaskan resource yang dibutuhkan dan penggunaannya.',
              ),
            ),
          ),
          gap,
          Text('Resource yang dibutuhkan', style: theme.textTheme.titleLarge),
          gap,
          _resourceTypeChoices(options.resourceTypes),
          gap,
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.large,
            children: [
              _select(
                key: ValueKey(('category', _resourceType)),
                label: 'Kategori',
                value: _category,
                items: _resourceType == null
                    ? []
                    : options.categoriesFor(_resourceType!),
                onChanged: (value) => setState(() => _category = value),
              ),
              _select(
                key: ValueKey(('intendedUse', _resourceType)),
                label: 'Peruntukan',
                value: _intendedUse,
                items: _resourceType == null
                    ? []
                    : options.intendedUsesFor(_resourceType!),
                onChanged: (value) => setState(() => _intendedUse = value),
              ),
            ],
          ),
          sectionGap,
          Text('Jumlah & preferensi', style: theme.textTheme.titleLarge),
          gap,
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.large,
            children: [
              RequestLabeledField(
                label: 'Jumlah dibutuhkan',
                child: TextFormField(
                  key: const ValueKey('request-quantity'),
                  controller: _quantity,
                  forceErrorText: _quantityError,
                  onChanged: (_) {
                    if (_quantityError == null) return;
                    setState(() {
                      _quantityError = null;
                      _error = null;
                    });
                  },
                  enabled: !_saving,
                  keyboardType: TextInputType.numberWithOptions(
                    decimal: quantityDecimals != 0,
                  ),
                  decoration: _formInput.copyWith(hintText: 'Jumlah resource'),
                  validator: (value) => _validateNumber(
                    value ?? '',
                    quantity: true,
                    decimals: quantityDecimals,
                  ),
                ),
              ),
              _select(
                label: 'Satuan',
                value: _unit,
                items: [
                  for (final unit in options.units)
                    (code: unit.code, label: unit.label),
                ],
                onChanged: (code) => setState(() => _unit = code),
              ),
            ],
          ),
          gap,
          RequestLabeledField(
            label: 'Preferensi harga',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.small,
              children: [
                for (final preference in _PricePreference.values)
                  _choiceButton(
                    label: preference.label,
                    selected: _pricePreference == preference,
                    onPressed: _saving
                        ? null
                        : () => setState(() => _pricePreference = preference),
                  ),
              ],
            ),
          ),
          if (_pricePreference == _PricePreference.capped) ...[
            gap,
            RequestLabeledField(
              label: 'Batas harga per satuan',
              child: TextFormField(
                controller: _price,
                enabled: !_saving,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: _formInput.copyWith(prefixText: 'Rp '),
                validator: (value) => (value ?? '').trim().isEmpty
                    ? 'Isi batas harga per satuan.'
                    : _validateNumber(value!, quantity: false, decimals: 2),
              ),
            ),
          ],
          sectionGap,
          Text('Area & batas waktu', style: theme.textTheme.titleLarge),
          gap,
          FormField<RequestLocation>(
            initialValue: _location,
            validator: (value) =>
                value == null ? 'Pilih lokasi kebutuhan.' : null,
            builder: (field) => RequestLocationInput(
              service: widget.service,
              label: 'Cari area kebutuhan',
              value: field.value,
              error: field.errorText,
              enabled: !_saving,
              onChanged: (location) {
                _location = location;
                field.didChange(location);
              },
            ),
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
            builder: (field) => RequestFormPicker(
              label: 'Terima tawaran sampai',
              placeholder: 'Pilih tanggal dan jam (WIB)',
              value: field.value == null
                  ? null
                  : formatRequestDeadline(field.value!),
              error: field.errorText,
              onPressed: _saving ? null : () => _pickDeadline(field),
            ),
          ),
          sectionGap,
          if (_error != null) ...[
            Text(_error!, style: TextStyle(color: colors.error)),
            if (_sessionExpired)
              TextButton(
                onPressed: () async {
                  final viewer = await showRequestSignIn(
                    context,
                    widget.service,
                  );
                  if (!mounted || viewer == null) return;
                  setState(() {
                    _sessionExpired = false;
                    _error = null;
                  });
                },
                child: const Text('Masuk kembali'),
              ),
            if (_unitConflict && widget.initial != null)
              TextButton(
                onPressed: _restoreResourceFields,
                child: const Text('Pulihkan pilihan resource'),
              ),
            gap,
          ],
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.medium,
            children: [
              FilledButton(
                style: requestButtonSize,
                onPressed: _saving ? null : _submit,
                child: Text(
                  _saving
                      ? 'Menyimpan…'
                      : widget.initial == null
                      ? 'Terbitkan request'
                      : 'Simpan perubahan',
                ),
              ),
              OutlinedButton(
                style: requestSecondaryButton(colors),
                onPressed: _saving ? null : () => Navigator.pop(context),
                child: const Text('Batal'),
              ),
            ],
          ),
          sectionGap,
          Text(
            'Request dapat diperbarui setelah diterbitkan.',
            style: theme.textTheme.bodySmall?.copyWith(
              fontSize: 13,
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  static const _formInput = InputDecoration(
    isDense: true,
    constraints: BoxConstraints(minHeight: requestControlHeight),
    contentPadding: EdgeInsets.symmetric(
      horizontal: AppSpacing.medium,
      vertical: 10,
    ),
  );

  Widget _resourceTypeChoices(List<RequestFilterOption> items) {
    final colors = Theme.of(context).colorScheme;
    final ordered = [
      ...items.where((item) => item.code == 'COMPOSTABLE_FOOD_WASTE'),
      ...items.where((item) => item.code != 'COMPOSTABLE_FOOD_WASTE'),
    ];
    return FormField<String>(
      key: ValueKey(_resourceFieldsLocked),
      initialValue: items.any((item) => item.code == _resourceType)
          ? _resourceType
          : null,
      validator: (value) => value == null ? 'Pilih jenis resource.' : null,
      builder: (field) => RequestLabeledField(
        label: 'Jenis resource',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.small,
              children: [
                for (final item in ordered)
                  _choiceButton(
                    label: requestResourceTypeLabel(item.code) ?? item.label,
                    selected: field.value == item.code,
                    onPressed: _saving || _resourceFieldsLocked
                        ? null
                        : () {
                            if (item.code == _resourceType) return;
                            field.didChange(item.code);
                            setState(() {
                              _resourceType = item.code;
                              _category = null;
                              _intendedUse = null;
                            });
                          },
                  ),
              ],
            ),
            if (field.errorText != null)
              Text(field.errorText!, style: TextStyle(color: colors.error)),
          ],
        ),
      ),
    );
  }

  Widget _choiceButton({
    required String label,
    required bool selected,
    required VoidCallback? onPressed,
  }) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      child: OutlinedButton(
        style: selected
            ? requestButtonSize.merge(
                OutlinedButton.styleFrom(
                  side: BorderSide(color: colors.primary),
                  backgroundColor: colors.primary,
                  foregroundColor: colors.onPrimary,
                ),
              )
            : requestSecondaryButton(colors),
        onPressed: onPressed,
        child: Text(label, textAlign: TextAlign.center),
      ),
    );
  }

  Widget _select({
    Key? key,
    required String label,
    required String? value,
    required List<RequestFilterOption> items,
    required ValueChanged<String?> onChanged,
  }) => RequestLabeledField(
    label: label,
    child: DropdownButtonFormField<String>(
      key: ValueKey((label, key, _resourceFieldsLocked)),
      initialValue: items.any((item) => item.code == value) ? value : null,
      isExpanded: true,
      hint: Text('Pilih ${label.toLowerCase()}'),
      decoration: _formInput,
      items: [
        for (final item in items)
          DropdownMenuItem(value: item.code, child: Text(item.label)),
      ],
      onChanged: _saving || _resourceFieldsLocked || items.isEmpty
          ? null
          : onChanged,
      validator: (value) =>
          value == null ? 'Pilih ${label.toLowerCase()}.' : null,
    ),
  );
}
