import 'dart:async';

import 'package:flutter/material.dart';

import '../../api/api_exception.dart';
import '../../models/request_location.dart';
import '../../services/request_service.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/resource_location_fields.dart';
import 'request_app_bar.dart';
import 'request_display.dart';
import 'request_form_controls.dart';

class RequestLocationInput extends StatefulWidget {
  const RequestLocationInput({
    super.key,
    required this.service,
    required this.label,
    required this.onChanged,
    this.value,
    this.error,
    this.enabled = true,
  });

  final RequestService service;
  final String label;
  final RequestLocation? value;
  final String? error;
  final ValueChanged<RequestLocation?> onChanged;
  final bool enabled;

  @override
  State<RequestLocationInput> createState() => _RequestLocationInputState();
}

class _RequestLocationInputState extends State<RequestLocationInput> {
  late final _query = TextEditingController(text: widget.value?.label);
  Timer? _debounce;
  int _revision = 0;
  bool _suggestionsUnavailable = false;
  bool _loading = false;
  String? _lookupError;
  List<RequestLocation>? _results;

  @override
  void didUpdateWidget(covariant RequestLocationInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled && oldWidget.enabled) {
      _invalidate();
      _loading = false;
    }
    final value = widget.value;
    if (value != null && value != oldWidget.value) {
      _query.value = TextEditingValue(
        text: value.label,
        selection: TextSelection.collapsed(offset: value.label.length),
      );
    }
  }

  @override
  void dispose() {
    _invalidate();
    _query.dispose();
    super.dispose();
  }

  void _invalidate() {
    _revision++;
    _debounce?.cancel();
  }

  void _type(String input) {
    _invalidate();
    final revision = _revision;
    final query = input.trim();
    if (widget.value != null) widget.onChanged(null);
    setState(() {
      _results = null;
      _loading = false;
      _lookupError = null;
    });
    if (query.length >= 2 && !_suggestionsUnavailable) {
      _debounce = Timer(const Duration(seconds: 1), () {
        if (revision == _revision) _lookup(query, automatic: true);
      });
    }
  }

  void _search() {
    final query = _query.text.trim();
    if (!widget.enabled || _loading || widget.value != null) return;
    if (query.length < 3) {
      setState(() => _lookupError = 'Tulis minimal 3 karakter untuk mencari.');
      return;
    }
    _lookup(query, automatic: false);
  }

  Future<void> _lookup(String query, {required bool automatic}) async {
    if (!mounted || !widget.enabled) return;
    _invalidate();
    final revision = _revision;
    setState(() {
      _loading = true;
      _lookupError = null;
      _results = null;
    });
    try {
      final places = await (automatic
          ? widget.service.suggestLocations(query)
          : widget.service.searchLocations(query));
      if (!mounted || revision != _revision) return;
      setState(() => _results = places);
    } on ApiException catch (error) {
      if (!mounted || revision != _revision) return;
      setState(() {
        if (automatic && [404, 501, 503].contains(error.statusCode)) {
          _suggestionsUnavailable = true;
        }
        _lookupError = switch (error.statusCode) {
          429 => 'Tunggu sebentar sebelum mencari lagi.',
          404 ||
          501 ||
          502 ||
          503 => 'Layanan pencarian lokasi belum tersedia.',
          _ => error.displayMessage,
        };
      });
    } finally {
      if (mounted && revision == _revision) setState(() => _loading = false);
    }
  }

  void _select(RequestLocation location) {
    _invalidate();
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = false;
      _results = null;
      _lookupError = null;
    });
    widget.onChanged(location);
  }

  Future<void> _openManualEntry() async {
    final value = await Navigator.of(context).push<RequestLocation>(
      MaterialPageRoute(
        builder: (_) => ManualResourceLocationPage(query: _query.text.trim()),
      ),
    );
    if (mounted && widget.enabled && value != null) _select(value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final selected = widget.value;
    final results = _results;
    final attribution =
        selected?.attribution ?? results?.firstOrNull?.attribution;
    final showManualSearch =
        _lookupError != null ||
        _suggestionsUnavailable ||
        results?.isEmpty == true;

    return RequestLabeledField(
      label: widget.label,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _query,
            enabled: widget.enabled,
            maxLength: 200,
            textInputAction: TextInputAction.search,
            onChanged: _type,
            onSubmitted: (_) => _search(),
            decoration: InputDecoration(
              hintText: 'Alamat atau area',
              counterText: '',
              isDense: true,
              constraints: const BoxConstraints(
                minHeight: requestControlHeight,
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.medium,
                vertical: 10,
              ),
              errorText: widget.error,
            ),
          ),
          if (_loading) ...[
            const SizedBox(height: AppSpacing.small),
            const LinearProgressIndicator(semanticsLabel: 'Mencari lokasi'),
          ],
          if (_lookupError != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.small),
              child: Text(_lookupError!, style: theme.textTheme.bodySmall),
            ),
          if (results != null) ...[
            if (results.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: AppSpacing.small),
                child: Text('Lokasi tidak ditemukan.'),
              ),
            for (final location in results)
              ListTile(
                dense: true,
                title: Text(location.label),
                subtitle: Text(location.area),
                onTap: widget.enabled ? () => _select(location) : null,
              ),
          ],
          if (selected != null) ...[
            const SizedBox(height: AppSpacing.small),
            ColoredBox(
              color: requestSelectionColor,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.medium),
                child: Text(
                  '✓ ${selected.area}',
                  style: TextStyle(color: colors.primary),
                ),
              ),
            ),
          ],
          if (attribution != null && attribution.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.small),
              child: Text(attribution, style: theme.textTheme.bodySmall),
            ),
          if (selected == null)
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                children: [
                  if (showManualSearch)
                    TextButton(
                      onPressed: widget.enabled && !_loading ? _search : null,
                      child: const Text('Cari alamat'),
                    ),
                  TextButton(
                    onPressed: widget.enabled ? _openManualEntry : null,
                    child: const Text('Isi lokasi manual'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class ManualResourceLocationPage extends StatefulWidget {
  const ManualResourceLocationPage({super.key, required this.query});

  final String query;

  @override
  State<ManualResourceLocationPage> createState() => _ManualLocationPageState();
}

class _ManualLocationPageState extends State<ManualResourceLocationPage> {
  late final _label = TextEditingController(text: widget.query);
  final _area = TextEditingController();
  final _latitude = TextEditingController();
  final _longitude = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _label.dispose();
    _area.dispose();
    _latitude.dispose();
    _longitude.dispose();
    super.dispose();
  }

  void _submit() {
    final label = _label.text.trim();
    final area = _area.text.trim();
    final latitude = double.tryParse(_latitude.text.replaceAll(',', '.'));
    final longitude = double.tryParse(_longitude.text.replaceAll(',', '.'));
    if (label.isEmpty ||
        area.isEmpty ||
        latitude == null ||
        !latitude.isFinite ||
        latitude.abs() > 90 ||
        longitude == null ||
        !longitude.isFinite ||
        longitude.abs() > 180) {
      setState(
        () => _error = 'Isi alamat, area, dan kedua koordinat yang valid.',
      );
      return;
    }

    Navigator.pop(
      context,
      RequestLocation(
        label: label,
        area: area,
        latitude: latitude,
        longitude: longitude,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: requestPageColor,
      appBar: requestAppBar(context),
      body: RequestPageBody(
        child: ListView(
          padding: requestFormPadding,
          children: [
            const RequestBackButton(),
            const SizedBox(height: AppSpacing.pageInset),
            Text(
              'Isi lokasi manual',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: AppSpacing.large),
            ResourceLocationFields(
              labelController: _label,
              areaController: _area,
              latitudeController: _latitude,
              longitudeController: _longitude,
              errors: {'location': ?_error},
            ),
            const SizedBox(height: AppSpacing.medium),
            FilledButton(
              style: requestButtonSize,
              onPressed: _submit,
              child: const Text('Gunakan lokasi ini'),
            ),
          ],
        ),
      ),
    );
  }
}
