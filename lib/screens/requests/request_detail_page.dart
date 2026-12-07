import 'package:flutter/material.dart';

import '../../api/api_exception.dart';
import '../../models/resource_request.dart';
import '../../services/request_service.dart';
import '../../services/reservation_service.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/status_badge.dart';
import '../reservations/offer_form_page.dart';
import 'request_display.dart';
import 'request_form_page.dart';

class RequestDetailPage extends StatefulWidget {
  const RequestDetailPage({
    super.key,
    required this.requestId,
    required this.service,
    required this.reservationService,
    this.owned = false,
    this.onEdited,
  });

  final int requestId;
  final RequestService service;
  final ReservationService reservationService;
  final bool owned;
  final VoidCallback? onEdited;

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

  Future<void> _openEdit(ResourceRequest request) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            RequestFormPage(service: widget.service, initial: request),
      ),
    );
    if (!mounted || saved != true) return;
    _reload();
    widget.onEdited?.call();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Perubahan request tersimpan.')),
    );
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
            return _RequestDetails(
              request: request,
              onOffer: widget.owned ? null : _openOffer,
              onEdit: widget.owned ? () => _openEdit(request) : null,
            );
          },
        ),
      ),
    );
  }
}

class _RequestDetails extends StatelessWidget {
  const _RequestDetails({
    required this.request,
    required this.onOffer,
    required this.onEdit,
  });

  final ResourceRequest request;
  final VoidCallback? onOffer;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final open = !request.isArchived && request.status == 'OPEN';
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
            label: requestStatusLabel(request),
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
        if (onEdit != null)
          OutlinedButton.icon(
            onPressed: onEdit,
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Edit Request'),
          ),
        if (open && onOffer != null)
          FilledButton(onPressed: onOffer, child: const Text('Tawarkan'))
        else if (!open)
          const Text('Permintaan ini sudah berhenti menerima penawaran.'),
      ],
    );
  }
}
