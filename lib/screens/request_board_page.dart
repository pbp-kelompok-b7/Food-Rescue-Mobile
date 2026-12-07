import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../api/api_client.dart';
import '../api/api_exception.dart';
import '../models/resource_request.dart';
import '../services/request_service.dart';
import '../theme/app_spacing.dart';

class RequestBoardPage extends StatefulWidget {
  const RequestBoardPage({super.key, this.service});

  final RequestService? service;

  @override
  State<RequestBoardPage> createState() => _RequestBoardPageState();
}

class _RequestBoardPageState extends State<RequestBoardPage> {
  late final RequestService _service =
      widget.service ?? RequestService(ApiClient());
  late Future<List<ResourceRequest>> _requests;

  @override
  void initState() {
    super.initState();
    _requests = _service.listPublic();
  }

  void _reload() {
    final requests = _service.listPublic();
    setState(() {
      _requests = requests;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FutureBuilder<List<ResourceRequest>>(
      future: _requests,
      builder: (context, snapshot) {
        final requests = snapshot.data ?? const <ResourceRequest>[];
        final error = snapshot.error;
        return ListView(
          padding: const EdgeInsets.all(AppSpacing.pageInset),
          children: [
            Text('Request Board', style: theme.textTheme.headlineSmall),
            const SizedBox(height: AppSpacing.large),
            if (snapshot.connectionState != ConnectionState.done)
              const LinearProgressIndicator(semanticsLabel: 'Memuat permintaan')
            else if (error != null) ...[
              Text(
                error is ApiException
                    ? error.displayMessage
                    : 'Daftar permintaan gagal dimuat.',
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton(
                  onPressed: _reload,
                  child: const Text('Coba lagi'),
                ),
              ),
            ] else if (requests.isEmpty) ...[
              const Text('Belum ada permintaan aktif.'),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton(
                  onPressed: _reload,
                  child: const Text('Muat ulang'),
                ),
              ),
            ] else
              for (final request in requests)
                _RequestCard(key: ValueKey(request.id), request: request),
          ],
        );
      },
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({super.key, required this.request});

  final ResourceRequest request;

  static const _categoryLabels = {
    'prepared_meal': 'Makanan siap saji',
    'bakery': 'Roti dan kue',
    'snack': 'Makanan ringan',
    'coffee_grounds': 'Ampas kopi',
    'fruit_vegetable_scraps': 'Sisa buah dan sayuran',
    'eggshells': 'Cangkang telur',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final category =
        _categoryLabels[request.category] ??
        request.category.replaceAll('_', ' ');
    final rawQuantity = request.quantityRemaining;
    final quantity = rawQuantity.contains('.')
        ? rawQuantity
              .replaceFirst(RegExp(r'0+$'), '')
              .replaceFirst(RegExp(r'\.$'), '')
              .replaceFirst('.', ',')
        : rawQuantity;
    final unit = switch (request.unit) {
      'PCS' => 'buah',
      'BOX' => 'boks',
      _ => request.unit.toLowerCase(),
    };
    final jakarta = request.validUntil.toUtc().add(const Duration(hours: 7));
    final deadline = DateFormat('dd/MM/yyyy, HH.mm').format(jakarta);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.medium),
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.large),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(category, style: theme.textTheme.titleLarge),
              const SizedBox(height: AppSpacing.small),
              Text('Dibutuhkan: $quantity $unit'),
              Text('Lokasi: ${request.area}'),
              Text('Batas permintaan: $deadline WIB'),
            ],
          ),
        ),
      ),
    );
  }
}
