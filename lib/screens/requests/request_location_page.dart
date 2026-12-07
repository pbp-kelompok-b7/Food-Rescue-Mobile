import 'package:flutter/material.dart';

import '../../api/api_exception.dart';
import '../../models/request_location.dart';
import '../../services/request_service.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/resource_location_fields.dart';

class RequestLocationPage extends StatefulWidget {
  const RequestLocationPage({
    super.key,
    required this.service,
    this.initialLocation,
  });

  final RequestService service;
  final RequestLocation? initialLocation;

  @override
  State<RequestLocationPage> createState() => _RequestLocationPageState();
}

class _RequestLocationPageState extends State<RequestLocationPage> {
  final _query = TextEditingController();
  late final _label = TextEditingController(
    text: widget.initialLocation?.label,
  );
  late final _area = TextEditingController(text: widget.initialLocation?.area);
  late final _latitude = TextEditingController(
    text: widget.initialLocation?.latitude.toString(),
  );
  late final _longitude = TextEditingController(
    text: widget.initialLocation?.longitude.toString(),
  );
  List<RequestLocation>? _results;
  String? _searchError;
  String? _manualError;
  bool _loading = false;
  bool _manual = false;

  @override
  void dispose() {
    _query.dispose();
    _label.dispose();
    _area.dispose();
    _latitude.dispose();
    _longitude.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    if (_loading) return;
    final query = _query.text.trim();
    if (query.length < 3) {
      setState(() {
        _results = null;
        _searchError = 'Masukkan minimal 3 karakter.';
      });
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _results = null;
      _searchError = null;
    });
    try {
      final results = await widget.service.searchLocations(query);
      if (mounted) setState(() => _results = results);
    } on ApiException catch (error) {
      if (mounted) setState(() => _searchError = error.displayMessage);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _useManualLocation() {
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
      setState(() {
        _manualError = 'Isi alamat, area, dan kedua koordinat yang valid.';
      });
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
    final results = _results;
    final attribution = results?.firstOrNull?.attribution;
    return Scaffold(
      appBar: AppBar(title: const Text('Pilih lokasi')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.pageInset),
          children: [
            if (_manual) ...[
              ResourceLocationFields(
                labelController: _label,
                areaController: _area,
                latitudeController: _latitude,
                longitudeController: _longitude,
                errors: {'location': ?_manualError},
              ),
              const SizedBox(height: AppSpacing.medium),
              FilledButton(
                onPressed: _useManualLocation,
                child: const Text('Gunakan lokasi ini'),
              ),
            ] else ...[
              TextField(
                controller: _query,
                enabled: !_loading,
                maxLength: 200,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _search(),
                decoration: const InputDecoration(
                  labelText: 'Alamat atau area',
                ),
              ),
              FilledButton(
                onPressed: _loading ? null : _search,
                child: const Text('Cari lokasi'),
              ),
              if (_loading)
                const LinearProgressIndicator(semanticsLabel: 'Mencari lokasi'),
              if (_searchError != null)
                Text(
                  _searchError!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              if (results != null) ...[
                if (results.isEmpty) const Text('Lokasi tidak ditemukan.'),
                for (final location in results)
                  ListTile(
                    title: Text(location.label),
                    subtitle: Text(location.area),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.pop(context, location),
                  ),
                if (attribution != null)
                  Text(
                    attribution,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ],
            ],
            TextButton(
              onPressed: () => setState(() => _manual = !_manual),
              child: Text(
                _manual ? 'Kembali ke pencarian' : 'Isi lokasi manual',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
