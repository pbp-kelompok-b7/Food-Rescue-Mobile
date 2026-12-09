import 'package:flutter/material.dart';

import '../../api/api_exception.dart';
import '../../models/resource_request.dart';
import '../../models/user_ref.dart';
import '../../services/request_service.dart';
import '../../services/reservation_service.dart';
import '../../theme/app_spacing.dart';
import '../reservations/reservation_inbox_page.dart';
import 'request_action_dialog.dart';
import 'request_app_bar.dart';
import 'request_display.dart';
import 'request_form_page.dart';
import 'request_offer_form_page.dart';
import 'request_sign_in_page.dart';

class RequestDetailPage extends StatefulWidget {
  const RequestDetailPage({
    super.key,
    required this.requestId,
    required this.service,
    required this.reservationService,
    this.owned = false,
    this.onChanged,
    this.onSignIn,
    this.onBrowseListings,
  });

  final int requestId;
  final RequestService service;
  final ReservationService reservationService;
  final bool owned;
  final void Function({required bool removed})? onChanged;
  final Future<UserRef?> Function()? onSignIn;
  final VoidCallback? onBrowseListings;

  @override
  State<RequestDetailPage> createState() => _RequestDetailPageState();
}

class _RequestDetailPageState extends State<RequestDetailPage> {
  late Future<ResourceRequest> _detail;
  late Future<({RequestViewer? user, String? error})> _viewer;

  @override
  void initState() {
    super.initState();
    _detail = widget.service.detail(widget.requestId);
    _viewer = _loadViewer();
  }

  Future<({RequestViewer? user, String? error})> _loadViewer() async {
    // "Mine" already passed the backend's ownership and authentication check.
    if (widget.owned) return (user: null, error: null);
    try {
      return (user: await widget.service.currentViewer(), error: null);
    } on ApiException catch (error) {
      return (
        user: null,
        error: error.isUnauthenticated ? null : error.displayMessage,
      );
    } on FormatException {
      return (user: null, error: 'Sesi gagal diperiksa.');
    }
  }

  void _reload() {
    final detail = widget.service.detail(widget.requestId);
    setState(() {
      _detail = detail;
      _viewer = _loadViewer();
    });
  }

  Future<void> _openOffer(
    ResourceRequest request,
    RequestViewer? viewer,
  ) async {
    if (!request.acceptsOffers) {
      _reload();
      return;
    }
    if (viewer == null) {
      final signedIn =
          await (widget.onSignIn?.call() ??
              showRequestSignIn(context, widget.service));
      if (!mounted || signedIn == null) return;
      if (signedIn.id == request.owner?.id) {
        _reload();
        return;
      }
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => RequestOfferFormPage(
          requestId: widget.requestId,
          service: widget.reservationService,
          requestService: widget.service,
        ),
      ),
    );
    if (mounted) _reload();
  }

  Future<void> _openReservations() async {
    final browseListings = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: requestAppBar(context, page: 'Reservasi saya'),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: requestMobileWidth),
                child: ReservationInboxPage(
                  service: widget.reservationService,
                  onBrowseListings: () => Navigator.of(context).pop(true),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (!mounted) return;
    if (browseListings == true && widget.onBrowseListings != null) {
      widget.onBrowseListings!();
      return;
    }
    _reload();
    widget.onChanged?.call(removed: false);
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
    widget.onChanged?.call(removed: false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Perubahan request tersimpan.')),
    );
  }

  Future<void> _manageRequest(RequestAction action) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => RequestActionDialog(
        requestId: widget.requestId,
        service: widget.service,
        action: action,
      ),
    );
    if (!mounted || result == null) return;

    final removed = action == RequestAction.delete;
    widget.onChanged?.call(removed: removed);
    if (!result) {
      _reload();
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          removed
              ? 'Request berhasil dihapus atau diarsipkan.'
              : 'Request berhasil ditutup.',
        ),
      ),
    );
    if (removed) {
      Navigator.pop(context);
    } else {
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: requestPageColor,
      appBar: requestAppBar(context, page: 'Detail permintaan'),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: requestMobileWidth),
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
                return FutureBuilder(
                  future: _viewer,
                  builder: (context, session) {
                    final checked =
                        session.connectionState == ConnectionState.done;
                    final viewer = session.data?.user;
                    final viewerError = checked ? session.data?.error : null;
                    final owner =
                        widget.owned ||
                        (checked &&
                            viewer != null &&
                            viewer.id == request.owner?.id);
                    final canEdit =
                        owner || (checked && viewer?.isAdmin == true);
                    final canManage = canEdit && !request.isArchived;
                    final canClose =
                        canManage &&
                        (request.status == 'OPEN' ||
                            request.status == 'ALLOCATED') &&
                        request.validUntil.isAfter(DateTime.now());
                    return _RequestDetails(
                      request: request,
                      guest: checked && viewer == null,
                      viewerError: viewerError,
                      onRetrySession: () =>
                          setState(() => _viewer = _loadViewer()),
                      onOffer: checked && !owner && viewerError == null
                          ? () => _openOffer(request, viewer)
                          : null,
                      onViewReservations: owner ? _openReservations : null,
                      onEdit: canEdit ? () => _openEdit(request) : null,
                      onClose: canClose
                          ? () => _manageRequest(RequestAction.close)
                          : null,
                      onDelete: canManage
                          ? () => _manageRequest(RequestAction.delete)
                          : null,
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _RequestDetails extends StatelessWidget {
  const _RequestDetails({
    required this.request,
    required this.guest,
    required this.viewerError,
    required this.onRetrySession,
    required this.onOffer,
    required this.onViewReservations,
    required this.onEdit,
    required this.onClose,
    required this.onDelete,
  });

  final ResourceRequest request;
  final bool guest;
  final String? viewerError;
  final VoidCallback onRetrySession;
  final VoidCallback? onOffer;
  final VoidCallback? onViewReservations;
  final VoidCallback? onEdit;
  final VoidCallback? onClose;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final open = request.acceptsOffers;
    final category = requestCategoryLabel(request.category);
    final use = requestUseLabel(request.intendedUse);
    final remaining = formatRequestQuantity(
      request.quantityRemaining,
      request.unit,
    );
    final total = formatRequestQuantity(request.quantityNeeded, request.unit);
    final offerButton = open && onOffer != null
        ? FilledButton(
            onPressed: onOffer,
            style: requestButtonSize.merge(
              FilledButton.styleFrom(backgroundColor: const Color(0xFF297A4A)),
            ),
            child: Text(guest ? 'Masuk untuk menawarkan' : 'Tawarkan resource'),
          )
        : null;
    final editButton = onEdit == null
        ? null
        : OutlinedButton(
            style: requestSecondaryButton(colors),
            onPressed: onEdit,
            child: const Text('Edit Request'),
          );
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: colors.onSurfaceVariant,
    );
    final helperText = muted?.copyWith(fontSize: 13, letterSpacing: 0);
    const betweenSections = SizedBox(height: AppSpacing.extraLarge);

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.pageInset,
        AppSpacing.extraLarge,
        AppSpacing.pageInset,
        44,
      ),
      children: [
        Text(
          'REQUEST / DETAIL',
          style: theme.textTheme.bodySmall?.copyWith(
            fontSize: 11,
            height: 16 / 11,
            letterSpacing: 0,
            color: colors.primary,
          ),
        ),
        const SizedBox(height: AppSpacing.small),
        Text(
          'Butuh ${category.toLowerCase()}',
          style: theme.textTheme.headlineMedium?.copyWith(fontSize: 22),
        ),
        const SizedBox(height: AppSpacing.small),
        Wrap(
          spacing: AppSpacing.small,
          runSpacing: AppSpacing.small,
          children: [
            _DetailBadge(
              label: request.donateOnly ? 'DONASI' : 'TERIMA PENAWARAN',
            ),
            _DetailBadge(
              label: request.isArchived ? 'DIARSIPKAN' : request.status,
            ),
          ],
        ),
        betweenSections,
        _RequestIllustration(category: category, use: use),
        betweenSections,
        Text(
          'Sisa $remaining dibutuhkan',
          style: theme.textTheme.titleLarge?.copyWith(fontSize: 20),
        ),
        const SizedBox(height: AppSpacing.extraSmall),
        Text('Untuk ${use.toLowerCase()}', style: muted),
        if (offerButton != null) ...[
          betweenSections,
          offerButton,
          betweenSections,
          DecoratedBox(
            decoration: BoxDecoration(
              color: requestIllustrationColor,
              borderRadius: BorderRadius.circular(AppRadius.control),
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.pageInset),
              child: Text(
                'Provider memilih lokasi resource saat menawarkan.',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 13,
                  letterSpacing: 0,
                ),
              ),
            ),
          ),
        ],
        if (editButton != null) ...[betweenSections, editButton],
        if (open && viewerError != null) ...[
          betweenSections,
          Text(viewerError!, style: muted),
          OutlinedButton(
            style: requestSecondaryButton(colors),
            onPressed: onRetrySession,
            child: const Text('Periksa sesi lagi'),
          ),
        ],
        if (!open) ...[
          betweenSections,
          Text(switch (request.status) {
            'ALLOCATED' =>
              'Sisa kebutuhan sudah dialokasikan dan menunggu pickup.',
            'FULFILLED' => 'Seluruh kebutuhan sudah diterima.',
            'EXPIRED' => 'Batas menerima penawaran sudah lewat.',
            _ => 'Permintaan ini sudah berhenti menerima penawaran.',
          }, style: muted),
        ],
        betweenSections,
        Text('Tentang kebutuhan', style: theme.textTheme.titleLarge),
        const SizedBox(height: AppSpacing.small),
        Text('$category untuk ${use.toLowerCase()}.', style: muted),
        if (request.owner case final owner? when owner.displayName.isNotEmpty)
          Text(
            '${owner.displayName} · ${requestReference(request.id)}',
            style: muted,
          ),
        betweenSections,
        Text('Jumlah & preferensi', style: theme.textTheme.titleLarge),
        const SizedBox(height: AppSpacing.medium),
        _RequestFact(label: 'Jumlah dibutuhkan', value: total),
        const SizedBox(height: AppSpacing.small),
        if (request.quantityAllocated case final allocated?) ...[
          _RequestFact(
            label: 'Sudah dialokasikan',
            value: formatRequestQuantity(allocated, request.unit),
          ),
          const SizedBox(height: AppSpacing.small),
        ],
        if (request.quantityFulfilled case final fulfilled?) ...[
          _RequestFact(
            label: 'Sudah diterima',
            value: formatRequestQuantity(fulfilled, request.unit),
          ),
          const SizedBox(height: AppSpacing.small),
        ],
        _RequestFact(
          label: 'Terima tawaran',
          value: formatRequestShortDeadline(request.validUntil),
        ),
        const SizedBox(height: AppSpacing.small),
        _RequestFact(
          label: 'Preferensi',
          value: '${requestBoardBudgetLabel(request)} · $use',
        ),
        betweenSections,
        Text('Area kebutuhan', style: theme.textTheme.titleLarge),
        const SizedBox(height: AppSpacing.small),
        Text(request.area, style: theme.textTheme.bodyLarge),
        const SizedBox(height: AppSpacing.small),
        Text(
          'Lokasi resource ditentukan provider sebelum persetujuan.',
          style: helperText,
        ),
        if (onViewReservations != null) ...[
          betweenSections,
          OutlinedButton(
            style: requestSecondaryButton(colors),
            onPressed: onViewReservations,
            child: const Text('Buka Reservasi'),
          ),
        ],
        if (onClose != null || onDelete != null) ...[
          betweenSections,
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.small,
            children: [
              if (onClose != null)
                OutlinedButton(
                  style: requestSecondaryButton(colors),
                  onPressed: onClose,
                  child: const Text('Tutup Request'),
                ),
              if (onDelete != null)
                FilledButton(
                  onPressed: onDelete,
                  style: requestButtonSize.merge(
                    FilledButton.styleFrom(backgroundColor: colors.error),
                  ),
                  child: const Text('Hapus / Arsipkan'),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _RequestIllustration extends StatelessWidget {
  const _RequestIllustration({required this.category, required this.use});

  final String category;
  final String use;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: requestIllustrationColor,
        borderRadius: BorderRadius.circular(AppRadius.dialog),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 210),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.extraLarge,
            vertical: AppSpacing.large,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                category,
                style: theme.textTheme.headlineMedium?.copyWith(
                  color: colors.primary,
                  fontSize: 22,
                ),
              ),
              const SizedBox(height: AppSpacing.pageInset),
              Center(
                child: CircleAvatar(
                  radius: 24,
                  backgroundColor: colors.surface,
                  foregroundColor: colors.primary,
                  child: const Icon(Icons.image_outlined, size: 32),
                ),
              ),
              const SizedBox(height: AppSpacing.medium),
              Text(
                'Kebutuhan komunitas',
                style: theme.textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.extraSmall),
              Text(
                '$category untuk ${use.toLowerCase()}.',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 13,
                  color: colors.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailBadge extends StatelessWidget {
  const _DetailBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: requestIllustrationColor,
        borderRadius: BorderRadius.circular(AppRadius.dialog),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            fontSize: 11,
            color: theme.colorScheme.primary,
          ),
        ),
      ),
    );
  }
}

class _RequestFact extends StatelessWidget {
  const _RequestFact({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              fontSize: 13,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        Expanded(flex: 3, child: Text(value)),
      ],
    );
  }
}
