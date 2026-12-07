import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/api_exception.dart';
import '../models/request_browse.dart';
import '../models/resource_request.dart';
import '../services/request_service.dart';
import '../services/reservation_service.dart';
import '../theme/app_spacing.dart';
import '../widgets/status_badge.dart';
import 'requests/request_detail_page.dart';
import 'requests/request_display.dart';
import 'requests/request_filter_sheet.dart';
import 'requests/request_form_page.dart';

class RequestBoardPage extends StatefulWidget {
  const RequestBoardPage({
    super.key,
    this.service,
    this.reservationService,
    this.mine = false,
  });

  final RequestService? service;
  final ReservationService? reservationService;
  final bool mine;

  @override
  State<RequestBoardPage> createState() => _RequestBoardPageState();
}

class _RequestBoardPageState extends State<RequestBoardPage> {
  late final ApiClient _apiClient = ApiClient();
  late final RequestService _service =
      widget.service ?? RequestService(_apiClient);
  late final ReservationService _reservationService =
      widget.reservationService ?? ReservationService(_apiClient);
  final _searchForm = GlobalKey<FormState>();
  final _searchController = TextEditingController();
  final _areaController = TextEditingController();
  final _scrollController = ScrollController();
  late Future<RequestPage> _requests;
  var _query = '';
  var _area = '';
  var _filters = const RequestFilters();
  var _page = 1;

  bool get _hasSearch =>
      _query.isNotEmpty || _area.isNotEmpty || _filters.toQuery().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _requests = _load(1);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _areaController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<RequestPage> _load(int page) {
    final list = widget.mine ? _service.listMine : _service.listPublic;
    return list(page: page, search: _query, area: _area, filters: _filters);
  }

  void _reload({int? page}) {
    final nextPage = page ?? _page;
    final requests = _load(nextPage);
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    setState(() {
      _page = nextPage;
      _requests = requests;
    });
  }

  void _search() {
    if (!_searchForm.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    _query = _searchController.text.trim();
    _area = _areaController.text.trim();
    _reload(page: 1);
  }

  void _reset() {
    _searchForm.currentState!.reset();
    _searchController.clear();
    _areaController.clear();
    _query = '';
    _area = '';
    _filters = const RequestFilters();
    _reload(page: 1);
  }

  Future<void> _openFilters() async {
    FocusScope.of(context).unfocus();
    final filters = await showModalBottomSheet<RequestFilters>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => RequestFilterSheet(filters: _filters, service: _service),
    );
    if (!mounted || filters == null) return;
    _filters = filters;
    _reload(page: 1);
  }

  void _openDetail(ResourceRequest request) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => RequestDetailPage(
          requestId: request.id,
          service: _service,
          reservationService: _reservationService,
          owned: widget.mine,
          onChanged: widget.mine
              ? ({required removed}) => _reload(page: removed ? 1 : null)
              : null,
        ),
      ),
    );
  }

  Future<void> _openMine() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Request Saya')),
          body: SafeArea(
            child: RequestBoardPage(
              service: _service,
              reservationService: _reservationService,
              mine: true,
            ),
          ),
        ),
      ),
    );
    if (mounted) _reload();
  }

  Future<void> _openCreate() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => RequestFormPage(service: _service)),
    );
    if (!mounted || created != true) return;
    _reset();
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Request berhasil dibuat.')));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FutureBuilder<RequestPage>(
      future: _requests,
      builder: (context, snapshot) {
        final data = snapshot.data;
        final error = snapshot.error;
        final needsSignIn =
            widget.mine && error is ApiException && error.isUnauthenticated;
        if (needsSignIn && snapshot.connectionState == ConnectionState.done) {
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.pageInset),
            children: [
              const Text('Masuk untuk melihat dan membuat request milikmu.'),
              const SizedBox(height: AppSpacing.medium),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton(
                  onPressed: () => _reload(page: 1),
                  child: const Text('Muat ulang'),
                ),
              ),
            ],
          );
        }
        final pageNotFound =
            error is ApiException && error.codes.contains('page_not_found');
        return ListView(
          controller: _scrollController,
          padding: const EdgeInsets.all(AppSpacing.pageInset),
          children: [
            if (!widget.mine)
              Text('Request Board', style: theme.textTheme.headlineSmall),
            Align(
              alignment: Alignment.centerLeft,
              child: widget.mine
                  ? FilledButton.icon(
                      onPressed:
                          snapshot.connectionState == ConnectionState.done &&
                              data != null
                          ? _openCreate
                          : null,
                      icon: const Icon(Icons.add),
                      label: const Text('Buat Request'),
                    )
                  : OutlinedButton.icon(
                      onPressed: _openMine,
                      icon: const Icon(Icons.assignment_ind_outlined),
                      label: const Text('Request Saya'),
                    ),
            ),
            const SizedBox(height: AppSpacing.large),
            Form(
              key: _searchForm,
              child: Column(
                children: [
                  TextFormField(
                    controller: _searchController,
                    maxLength: 100,
                    textInputAction: TextInputAction.search,
                    decoration: const InputDecoration(
                      labelText: 'Cari kebutuhan',
                      prefixIcon: Icon(Icons.search),
                      counterText: '',
                    ),
                    validator: (value) {
                      final length = value?.trim().length ?? 0;
                      return length == 1
                          ? 'Masukkan minimal 2 karakter.'
                          : null;
                    },
                    onFieldSubmitted: (_) => _search(),
                  ),
                  const SizedBox(height: AppSpacing.medium),
                  TextFormField(
                    controller: _areaController,
                    maxLength: 100,
                    textInputAction: TextInputAction.search,
                    decoration: const InputDecoration(
                      labelText: 'Area',
                      prefixIcon: Icon(Icons.place_outlined),
                      counterText: '',
                    ),
                    onFieldSubmitted: (_) => _search(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.small),
            Wrap(
              spacing: AppSpacing.small,
              runSpacing: AppSpacing.small,
              children: [
                FilledButton(onPressed: _search, child: const Text('Cari')),
                OutlinedButton.icon(
                  onPressed: _openFilters,
                  icon: const Icon(Icons.tune),
                  label: Text(
                    _filters.toQuery().isEmpty ? 'Filter' : 'Filter aktif',
                  ),
                ),
                if (_hasSearch)
                  TextButton(
                    onPressed: _reset,
                    child: const Text('Reset pencarian'),
                  ),
              ],
            ),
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
                  onPressed: pageNotFound ? () => _reload(page: 1) : _reload,
                  child: Text(
                    pageNotFound ? 'Ke halaman pertama' : 'Coba lagi',
                  ),
                ),
              ),
            ] else if (data == null || data.results.isEmpty) ...[
              Text(
                _hasSearch
                    ? 'Tidak ada permintaan yang sesuai.'
                    : widget.mine
                    ? 'Kamu belum punya request.'
                    : 'Belum ada permintaan aktif.',
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton(
                  onPressed: _reload,
                  child: const Text('Muat ulang'),
                ),
              ),
            ] else ...[
              Text('${data.count} permintaan ditemukan'),
              const SizedBox(height: AppSpacing.small),
              for (final request in data.results)
                _RequestCard(
                  key: ValueKey(request.id),
                  request: request,
                  showStatus: widget.mine,
                  onTap: () => _openDetail(request),
                ),
              if (data.previous != null || data.next != null)
                Center(
                  child: Wrap(
                    spacing: AppSpacing.small,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    alignment: WrapAlignment.center,
                    children: [
                      IconButton(
                        tooltip: 'Halaman sebelumnya',
                        onPressed: data.previous != null && _page > 1
                            ? () => _reload(page: _page - 1)
                            : null,
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Text('Halaman $_page'),
                      IconButton(
                        tooltip: 'Halaman berikutnya',
                        onPressed: data.next != null
                            ? () => _reload(page: _page + 1)
                            : null,
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        );
      },
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({
    super.key,
    required this.request,
    required this.onTap,
    required this.showStatus,
  });

  final ResourceRequest request;
  final VoidCallback onTap;
  final bool showStatus;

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
                if (showStatus) ...[
                  StatusBadge(
                    label: requestStatusLabel(request),
                    tone: !request.isArchived && request.status == 'OPEN'
                        ? StatusBadgeTone.success
                        : StatusBadgeTone.neutral,
                  ),
                  const SizedBox(height: AppSpacing.small),
                ],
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
