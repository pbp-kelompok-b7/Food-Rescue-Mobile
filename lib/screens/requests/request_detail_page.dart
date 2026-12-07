import 'package:flutter/material.dart';

import '../../api/api_exception.dart';
import '../../models/resource_request.dart';
import '../../services/request_service.dart';
import '../../services/reservation_service.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/status_badge.dart';
import '../reservations/offer_form_page.dart';
import 'request_display.dart';

class RequestDetailPage extends StatefulWidget {
  const RequestDetailPage({
    super.key,
    required this.requestId,
    required this.service,
    required this.reservationService,
  });

  final int requestId;
  final RequestService service;
  final ReservationService reservationService;

  @override
  State<RequestDetailPage> createState() => _RequestDetailPageState();
}

class _RequestDetailPageState extends State<RequestDetailPage> {
  late Future<ResourceRequest> _detail;

  @override
  void initState() {
    super.initState();
    _detail = widget.service.detail(widget.requestId);
  }

  void _reload() {
    final detail = widget.service.detail(widget.requestId);
    setState(() {
      _detail = detail;
    });
  }

  Future<void> _openOffer() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => OfferFormPage(
          requestId: widget.requestId,
          service: widget.reservationService,
        ),
      ),
    );
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detail permintaan')),
      body: SafeArea(
        child: FutureBuilder<ResourceRequest>(
          future: _detail,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(
                child: CircularProgressIndicator(
                  semanticsLabel: 'Memuat detail permintaan',
                ),
              );
            }

            final error = snapshot.error;
            if (error != null) {
              final unavailable =
                  error is ApiException && error.statusCode == 404;
              final message = unavailable
                  ? 'Permintaan ini sudah tidak tersedia.'
                  : error is ApiException
                  ? error.displayMessage
                  : 'Detail permintaan gagal dimuat.';
              return ListView(
                padding: const EdgeInsets.all(AppSpacing.pageInset),
                children: [
                  Text(message),
                  if (!unavailable)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton(
                        onPressed: _reload,
                        child: const Text('Coba lagi'),
                      ),
                    ),
                ],
              );
            }

            final request = snapshot.requireData;
            return _RequestDetails(request: request, onOffer: _openOffer);
          },
        ),
      ),
    );
  }
}

class _RequestDetails extends StatelessWidget {
  const _RequestDetails({required this.request, required this.onOffer});

  final ResourceRequest request;
  final VoidCallback onOffer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final open = !request.isArchived && request.status == 'OPEN';
    final status = request.isArchived
        ? 'Diarsipkan'
        : switch (request.status) {
            'OPEN' => 'Terbuka',
            'ALLOCATED' => 'Dialokasikan',
            'FULFILLED' => 'Terpenuhi',
            'CLOSED' => 'Ditutup',
            'EXPIRED' => 'Kedaluwarsa',
            _ => request.status,
          };
    final intendedUse = switch (request.intendedUse) {
      'HUMAN_CONSUMPTION' => 'Konsumsi manusia',
      'COMPOSTING' => 'Kompos',
      'BSF' => 'Budidaya BSF',
      'ANIMAL_FEED' => 'Pakan hewan',
      'UPCYCLING' => 'Upcycling',
      _ => request.intendedUse.replaceAll('_', ' '),
    };
    final maxUnitPrice = request.maxUnitPrice;
    final budget = request.donateOnly
        ? 'Hanya donasi'
        : maxUnitPrice == null
        ? 'Terima donasi atau penjualan'
        : 'Maks. Rp ${formatRequestDecimal(maxUnitPrice)} per satuan';

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.pageInset),
      children: [
        Text(
          requestCategoryLabel(request.category),
          style: theme.textTheme.headlineSmall,
        ),
        const SizedBox(height: AppSpacing.small),
        Align(
          alignment: Alignment.centerLeft,
          child: StatusBadge(
            label: status,
            tone: open ? StatusBadgeTone.success : StatusBadgeTone.neutral,
          ),
        ),
        const SizedBox(height: AppSpacing.large),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Sisa kebutuhan'),
          subtitle: Text(
            '${formatRequestQuantity(request.quantityRemaining, request.unit)} '
            'dari ${formatRequestQuantity(request.quantityNeeded, request.unit)}',
          ),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Area kebutuhan'),
          subtitle: Text(request.area),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Batas permintaan'),
          subtitle: Text(formatRequestDeadline(request.validUntil)),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Peruntukan'),
          subtitle: Text(intendedUse),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Preferensi penawaran'),
          subtitle: Text(budget),
        ),
        const SizedBox(height: AppSpacing.large),
        if (open)
          FilledButton(onPressed: onOffer, child: const Text('Tawarkan'))
        else
          const Text('Permintaan ini sudah berhenti menerima penawaran.'),
      ],
    );
  }
}
