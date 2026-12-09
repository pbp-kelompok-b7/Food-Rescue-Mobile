import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/api_exception.dart';
import '../models/request_browse.dart';
import '../models/resource_request.dart';
import '../models/user_ref.dart';
import '../services/request_service.dart';
import '../services/reservation_service.dart';
import '../theme/app_spacing.dart';
import 'requests/request_app_bar.dart';
import 'requests/request_detail_page.dart';
import 'requests/request_display.dart';
import 'requests/request_filter_sheet.dart';
import 'requests/request_form_page.dart';
import 'requests/request_sign_in_page.dart';

class RequestBoardPage extends StatefulWidget {
  const RequestBoardPage({
    super.key,
    this.service,
    this.reservationService,
    this.mine = false,
    this.onSignIn,
    this.footer,
  });

  final RequestService? service;
  final ReservationService? reservationService;
  final bool mine;
  final Future<UserRef?> Function()? onSignIn;
  final Widget? footer;

  @override
  RequestBoardPageState createState() => RequestBoardPageState();
}

class RequestBoardPageState extends State<RequestBoardPage> {
  late final ApiClient _apiClient = ApiClient();
  late final RequestService _service =
      widget.service ?? RequestService(_apiClient);
  late final ReservationService _reservationService =
      widget.reservationService ?? ReservationService(_apiClient);
  final _searchForm = GlobalKey<FormState>();
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  late Future<RequestPage> _requests;
  var _query = '';
  var _area = '';
  var _filters = const RequestFilters();
  var _page = 1;
  var _checkingCreate = false;
  String? _createError;

  bool get _hasSearch =>
      _query.isNotEmpty ||
      _area.isNotEmpty ||
      _filters.toQuery(mine: widget.mine).isNotEmpty;

  @override
  void initState() {
    super.initState();
    _requests = _load(1);
  }

  @override
  void dispose() {
    _searchController.dispose();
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
    _reload(page: 1);
  }

  void _reset() {
    _searchForm.currentState?.reset();
    _searchController.clear();
    _query = '';
    _area = '';
    _filters = const RequestFilters();
    _reload(page: 1);
  }

  Future<void> _openFilters() async {
    FocusScope.of(context).unfocus();
    final selection = await showModalBottomSheet<RequestFilterSelection>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: requestMobileWidth),
      builder: (_) => RequestFilterSheet(
        filters: _filters,
        area: _area,
        service: _service,
        mine: widget.mine,
      ),
    );
    if (!mounted || selection == null) return;
    _filters = selection.filters;
    _area = selection.area;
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
          onSignIn: widget.onSignIn,
          onChanged: ({required removed}) => _reload(page: removed ? 1 : null),
        ),
      ),
    );
  }

  Future<void> openDashboard() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: requestAppBar(context, page: 'Dashboard'),
          body: SafeArea(
            child: RequestBoardPage(
              service: _service,
              reservationService: _reservationService,
              mine: true,
              onSignIn: widget.onSignIn,
            ),
          ),
        ),
      ),
    );
    if (mounted) _reload();
  }

  Future<void> _openCreate() async {
    if (_checkingCreate) return;
    if (!widget.mine) {
      setState(() {
        _checkingCreate = true;
        _createError = null;
      });
      try {
        final viewer = await _service.currentViewer();
        if (!mounted) return;
        if (viewer == null) {
          final user = await _signIn();
          if (user == null) return;
        }
      } on ApiException catch (error) {
        if (!mounted) return;
        setState(() => _createError = error.displayMessage);
        return;
      } on FormatException {
        if (mounted) {
          setState(() => _createError = 'Sesi gagal diperiksa. Coba lagi.');
        }
        return;
      } finally {
        if (mounted) setState(() => _checkingCreate = false);
      }
    }
    if (!mounted) return;
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => RequestFormPage(service: _service)),
    );
    if (!mounted || created != true) return;
    _reset();
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Request berhasil dibuat.')));
  }

  Future<UserRef?> _signIn() =>
      widget.onSignIn?.call() ?? showRequestSignIn(context, _service);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: requestMobileWidth),
        child: FutureBuilder<RequestPage>(
          future: _requests,
          builder: (context, snapshot) {
            final error = snapshot.error;
            final needsSignIn =
                widget.mine && error is ApiException && error.isUnauthenticated;
            if (needsSignIn &&
                snapshot.connectionState == ConnectionState.done) {
              return ListView(
                padding: const EdgeInsets.all(AppSpacing.pageInset),
                children: [
                  const Text('Masuk untuk melihat Request Saya.'),
                  const SizedBox(height: AppSpacing.medium),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton(
                      onPressed: () async {
                        final viewer = await _signIn();
                        if (mounted && viewer != null) _reload(page: 1);
                      },
                      child: const Text('Masuk'),
                    ),
                  ),
                ],
              );
            }
            final results = _RequestResults(
              snapshot: snapshot,
              page: _page,
              mine: widget.mine,
              hasSearch: _hasSearch,
              openDetail: _openDetail,
              reload: _reload,
            );
            return ListView(
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.pageInset,
                AppSpacing.pageInset,
                AppSpacing.pageInset,
                40,
              ),
              children: [
                ColoredBox(
                  color: widget.mine ? Colors.transparent : colors.surface,
                  child: Padding(
                    padding: const EdgeInsets.only(
                      bottom: AppSpacing.extraLarge,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.mine
                              ? 'DASHBOARD / REQUEST SAYA'
                              : 'REQUEST / SALING MEMBANTU',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 11,
                            color: colors.primary,
                          ),
                        ),
                        SizedBox(height: widget.mine ? AppSpacing.medium : 54),
                        Text(
                          widget.mine
                              ? 'Request saya'
                              : 'Yang kamu punya, mereka butuhkan.',
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontSize: 25,
                            height: 1.24,
                            color: colors.onSurface,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.extraSmall),
                        Text(
                          widget.mine
                              ? 'Kelola kebutuhan dan lihat histori semua status, termasuk request yang diarsipkan.'
                              : 'Lihat kebutuhan pangan dan bahan organik di sekitarmu.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                            fontSize: 14,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.extraLarge),
                _searchControls(snapshot.hasData),
                if (_createError != null) ...[
                  const SizedBox(height: AppSpacing.small),
                  Text(_createError!, style: TextStyle(color: colors.error)),
                ],
                const SizedBox(height: AppSpacing.medium),
                OutlinedButton(
                  onPressed: _openFilters,
                  style: requestSecondaryButton(colors),
                  child: const Text('Filter'),
                ),
                const SizedBox(height: AppSpacing.medium),
                ..._filterSummary(theme),
                const SizedBox(height: AppSpacing.extraLarge),
                results,
                if (_hasSearch)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: _reset,
                      child: const Text('Reset pencarian'),
                    ),
                  ),
                if (!widget.mine) ...[
                  const SizedBox(height: AppSpacing.large),
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.medium),
                    child: Text(
                      'Masuk untuk membuat request atau menawarkan resource.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
                ?widget.footer,
              ],
            );
          },
        ),
      ),
    );
  }

  List<Widget> _filterSummary(ThemeData theme) {
    final style = theme.textTheme.bodySmall?.copyWith(
      fontSize: 12,
      height: 16 / 12,
      letterSpacing: 0,
      color: theme.colorScheme.primary,
    );
    return [
      Text(
        requestResourceTypeLabel(_filters.resourceType) ?? 'Semua jenis',
        style: style,
      ),
      const SizedBox(height: AppSpacing.medium),
      Text(switch (_filters.donateOnly) {
        'true' => 'Donasi saja',
        'false' => 'Donasi atau berbayar',
        _ => 'Semua preferensi',
      }, style: style),
      if (_filters.status.isNotEmpty) ...[
        const SizedBox(height: AppSpacing.small),
        Text(requestStatusName(_filters.status), style: style),
      ],
      if (_area.isNotEmpty) ...[
        const SizedBox(height: AppSpacing.small),
        Text(_area, style: style),
      ],
    ];
  }

  Widget _searchControls(bool canCreate) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final buttonText = theme.textTheme.labelLarge?.copyWith(
      letterSpacing: 0,
      height: 20 / 14,
    );
    final create = FilledButton(
      onPressed: _checkingCreate || (widget.mine && !canCreate)
          ? null
          : _openCreate,
      style: requestButtonSize.merge(
        FilledButton.styleFrom(
          backgroundColor: colors.tertiary,
          foregroundColor: colors.onTertiary,
          textStyle: buttonText,
        ),
      ),
      child: const Text('+ Buat request'),
    );
    final query = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Cari kebutuhan', style: buttonText),
        const SizedBox(height: AppSpacing.small),
        TextFormField(
          controller: _searchController,
          maxLength: 100,
          style: theme.textTheme.bodyLarge?.copyWith(letterSpacing: 0),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Ampas kopi, nasi kotak…',
            counterText: '',
            isDense: true,
            constraints: const BoxConstraints(minHeight: requestControlHeight),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.medium,
              vertical: 10,
            ),
          ),
          validator: (value) =>
              value?.trim().length == 1 ? 'Masukkan minimal 2 karakter.' : null,
          onFieldSubmitted: (_) => _search(),
        ),
      ],
    );
    final search = DecoratedBox(
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.all(Radius.circular(AppRadius.control)),
        boxShadow: [
          BoxShadow(
            color: Color(0x08000000),
            offset: Offset(0, 1),
            blurRadius: 3,
          ),
          requestCardShadow,
        ],
      ),
      child: FilledButton(
        onPressed: _search,
        style: requestButtonSize.merge(
          FilledButton.styleFrom(
            textStyle: buttonText,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.medium),
          ),
        ),
        child: const Text('Cari request', maxLines: 1),
      ),
    );

    return Form(
      key: _searchForm,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          create,
          const SizedBox(height: AppSpacing.extraLarge),
          query,
          const SizedBox(height: AppSpacing.extraLarge),
          search,
        ],
      ),
    );
  }
}

class _RequestResults extends StatelessWidget {
  const _RequestResults({
    required this.snapshot,
    required this.page,
    required this.mine,
    required this.hasSearch,
    required this.openDetail,
    required this.reload,
  });

  final AsyncSnapshot<RequestPage> snapshot;
  final int page;
  final bool mine;
  final bool hasSearch;
  final ValueChanged<ResourceRequest> openDetail;
  final void Function({int? page}) reload;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final data = snapshot.data;
    final error = snapshot.error;
    final pageNotFound =
        error is ApiException && error.codes.contains('page_not_found');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          mine ? 'Histori kebutuhan' : 'Kebutuhan yang masih terbuka',
          style: theme.textTheme.titleLarge,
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
              onPressed: pageNotFound ? () => reload(page: 1) : reload,
              child: Text(pageNotFound ? 'Ke halaman pertama' : 'Coba lagi'),
            ),
          ),
        ] else if (data == null || data.results.isEmpty) ...[
          Text(
            hasSearch
                ? 'Tidak ada permintaan yang sesuai.'
                : mine
                ? 'Kamu belum punya request.'
                : 'Belum ada permintaan aktif.',
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton(
              onPressed: reload,
              child: const Text('Muat ulang'),
            ),
          ),
        ] else ...[
          if (mine) ...[
            Text(
              '${data.count} request ditemukan',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.large),
          ],
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.large,
            children: [for (final request in data.results) _card(request)],
          ),
          if (data.previous != null || data.next != null) ...[
            const SizedBox(height: AppSpacing.large),
            Center(
              child: Wrap(
                spacing: AppSpacing.small,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.center,
                children: [
                  Tooltip(
                    message: 'Halaman sebelumnya',
                    child: OutlinedButton(
                      onPressed: data.previous != null && page > 1
                          ? () => reload(page: page - 1)
                          : null,
                      child: const Text('Sebelumnya'),
                    ),
                  ),
                  Text('Halaman $page'),
                  Tooltip(
                    message: 'Halaman berikutnya',
                    child: OutlinedButton(
                      onPressed: data.next != null
                          ? () => reload(page: page + 1)
                          : null,
                      child: const Text('Berikutnya'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ],
    );
  }

  Widget _card(ResourceRequest request) => _RequestCard(
    key: ValueKey(request.id),
    request: request,
    mine: mine,
    onTap: () => openDetail(request),
  );
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({
    super.key,
    required this.request,
    required this.onTap,
    required this.mine,
  });

  final ResourceRequest request;
  final VoidCallback onTap;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final type = requestResourceTypeLabel(request.resourceType);
    final quantity = formatRequestQuantity(
      request.quantityRemaining,
      request.unit,
    );
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: colors.onSurfaceVariant,
    );

    return DecoratedBox(
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.all(Radius.circular(AppRadius.control)),
        boxShadow: [requestCardShadow],
      ),
      child: Card(
        margin: EdgeInsets.zero,
        color: colors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: colors.outlineVariant),
          borderRadius: BorderRadius.circular(AppRadius.control),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.pageInset + 1),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.large,
              children: [
                Text(
                  'DIBUTUHKAN',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colors.onPrimaryContainer,
                  ),
                ),
                if (type != null)
                  Container(
                    constraints: const BoxConstraints(minWidth: 129),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.small,
                      vertical: AppSpacing.extraSmall,
                    ),
                    decoration: BoxDecoration(
                      color: colors.tertiaryContainer,
                      borderRadius: BorderRadius.circular(AppRadius.control),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: AppSpacing.extraSmall,
                      children: [
                        if (request.resourceType == 'PACKAGED_FOOD_SURPLUS')
                          Icon(
                            Icons.inventory_2_outlined,
                            size: 16,
                            color: colors.onTertiaryContainer,
                          ),
                        Text(
                          type,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onTertiaryContainer,
                          ),
                        ),
                      ],
                    ),
                  ),
                Text(
                  'Kebutuhan ${requestCategoryLabel(request.category)}',
                  style: theme.textTheme.titleLarge?.copyWith(fontSize: 20),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Sisa kebutuhan $quantity',
                      style: theme.textTheme.titleMedium,
                    ),
                    if (mine &&
                        (request.quantityAllocated != null ||
                            request.quantityFulfilled != null))
                      Text(
                        [
                          'Total ${formatRequestQuantity(request.quantityNeeded, request.unit)}',
                          if (request.quantityAllocated case final allocated?)
                            'Alokasi ${formatRequestQuantity(allocated, request.unit)}',
                          if (request.quantityFulfilled case final fulfilled?)
                            'Terpenuhi ${formatRequestQuantity(fulfilled, request.unit)}',
                        ].join(' · '),
                        style: muted,
                      ),
                  ],
                ),
                Text(requestBoardBudgetLabel(request), style: muted),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.schedule,
                      size: 16,
                      color: colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: AppSpacing.small),
                    Expanded(
                      child: Text(
                        'Terima penawaran sampai ${formatRequestShortDeadline(request.validUntil)}',
                      ),
                    ),
                  ],
                ),
                Text(
                  'Pemanfaatan: ${requestUseLabel(request.intendedUse)}',
                  style: muted,
                ),
                Text(request.area, style: muted),
                Text(
                  mine ? requestStatusLabel(request) : request.status,
                  style: muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
