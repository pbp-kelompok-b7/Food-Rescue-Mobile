import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/api_exception.dart';
import '../models/resource_request.dart';
import '../services/request_service.dart';
import '../services/reservation_service.dart';
import '../theme/app_spacing.dart';
import 'requests/request_detail_page.dart';
import 'requests/request_display.dart';

class RequestBoardPage extends StatefulWidget {
  const RequestBoardPage({super.key, this.service, this.reservationService});

  final RequestService? service;
  final ReservationService? reservationService;

  @override
  State<RequestBoardPage> createState() => _RequestBoardPageState();
}

class _RequestBoardPageState extends State<RequestBoardPage> {
  late final ApiClient _apiClient = ApiClient();
  late final RequestService _service =
      widget.service ?? RequestService(_apiClient);
  late final ReservationService _reservationService =
      widget.reservationService ?? ReservationService(_apiClient);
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

  void _openDetail(ResourceRequest request) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => RequestDetailPage(
          requestId: request.id,
          service: _service,
          reservationService: _reservationService,
        ),
      ),
    );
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
                _RequestCard(
                  key: ValueKey(request.id),
                  request: request,
                  onTap: () => _openDetail(request),
                ),
          ],
        );
      },
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({super.key, required this.request, required this.onTap});

  final ResourceRequest request;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final quantity = formatRequestQuantity(
      request.quantityRemaining,
      request.unit,
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.medium),
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.large),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        requestCategoryLabel(request.category),
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
                const SizedBox(height: AppSpacing.small),
                Text('Dibutuhkan: $quantity'),
                Text('Lokasi: ${request.area}'),
                Text(
                  'Batas permintaan: ${formatRequestDeadline(request.validUntil)}',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
