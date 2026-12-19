// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../data/resource_updates.dart';

import '../../api/api_client.dart';
import '../../api/api_exception.dart';
import '../../models/reservation.dart';
import '../../models/user_ref.dart';
import '../../services/reservation_service.dart';
import '../../theme/app_spacing.dart';
import 'offer_form_page.dart';
import 'reservation_detail_page.dart';
import 'reservation_widgets.dart';

class ReservationInboxPage extends StatefulWidget {
  const ReservationInboxPage({
    super.key,
    this.onNavigate,
    required this.onBrowseListings,
    this.service,
    this.footer,
    this.onHome,
    this.onMenu,
    this.onAccount,
    this.onSignIn,
  });

  final ReservationService? service;
  final Widget? footer;
  final VoidCallback onBrowseListings;
  final VoidCallback? onHome;
  final VoidCallback? onMenu;
  final VoidCallback? onAccount;
  final Future<bool> Function()? onSignIn;

  final ValueChanged<String>? onNavigate;

  @override
  State<ReservationInboxPage> createState() => _ReservationInboxPageState();
}

class _ReservationInboxPageState extends State<ReservationInboxPage> {
  late final ReservationService _service =
      widget.service ?? ReservationService(ApiClient());

  ReservationPage? _pageData;
  UserRef? _viewer;
  Object? _loadError;
  String? _viewerError;
  bool _loading = true;
  bool get _sessionExpired =>
      _loadError is ApiException &&
      (_loadError as ApiException).isUnauthenticated;
  String? _role;
  String? _status;
  String? _sourceType;
  int _page = 1;
  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    _load();
    ResourceUpdates.instance.addListener(_load);
  }

  @override
  void dispose() {
    ResourceUpdates.instance.removeListener(_load);
    super.dispose();
  }

  Future<void> _signInAndReload() async {
    final signIn = widget.onSignIn;
    if (signIn == null || !await signIn() || !mounted) return;
    _page = 1;
    await _load();
  }

  Future<void> _load() async {
    final generation = ++_loadGeneration;
    setState(() {
      _loading = true;
      _loadError = null;
      _viewerError = null;
    });

    try {
      final pageData = await _service.list(
        role: _role,
        status: _status,
        sourceType: _sourceType,
        page: _page,
        pageSize: 20,
      );
      if (!mounted || generation != _loadGeneration) return;
      setState(() => _pageData = pageData);

      try {
        final viewer = await _service.currentViewer();
        if (mounted && generation == _loadGeneration) {
          if (viewer == null) {
            throw ApiException(statusCode: 401, message: 'Sesi berakhir.');
          }
          setState(() => _viewer = viewer);
        }
      } on ApiException catch (error) {
        if (mounted && generation == _loadGeneration) {
          if (error.isUnauthenticated) {
            _handleExpiredSession(error);
          } else {
            setState(() => _viewerError = error.displayMessage);
          }
        }
      } on FormatException catch (error) {
        if (mounted && generation == _loadGeneration) {
          setState(() => _viewerError = error.message);
        }
      }
    } on ApiException catch (error) {
      if (mounted && generation == _loadGeneration) {
        if (error.isUnauthenticated) {
          _handleExpiredSession(error);
        } else {
          setState(() => _loadError = error);
        }
      }
    } on FormatException catch (error) {
      if (mounted && generation == _loadGeneration) {
        setState(() => _loadError = error);
      }
    } finally {
      if (mounted && generation == _loadGeneration) {
        setState(() => _loading = false);
      }
    }
  }

  void _updateFilters({String? role, String? status, String? sourceType}) {
    setState(() {
      if (role != null) _role = role.isEmpty ? null : role;
      if (status != null) _status = status.isEmpty ? null : status;
      if (sourceType != null) {
        _sourceType = sourceType.isEmpty ? null : sourceType;
      }
      _page = 1;
    });
    _load();
  }

  Future<void> _openOfferForm() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) =>
            OfferFormPage(service: _service, onNavigate: widget.onNavigate),
      ),
    );
    if (mounted) _load();
  }

  Future<void> _openDetail(Reservation reservation) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ReservationDetailPage(
          onNavigate: widget.onNavigate,
          id: reservation.id,
          service: _service,
          onHome: widget.onHome,
          onMenu: widget.onMenu,
          onAccount: widget.onAccount,
        ),
      ),
    );
    if (mounted) _load();
  }

  void _handleExpiredSession(ApiException error) {
    setState(() {
      _loadError = error;
      _pageData = null;
      _viewer = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpacing.pageInset),
            children: [
              Text(
                'MATCH / RESERVASI',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: AppSpacing.small),
              Text('Reservasi saya', style: theme.textTheme.headlineMedium),
              const SizedBox(height: AppSpacing.small),
              Text(
                'Pantau claim dan penawaran yang kamu ikuti sebagai provider maupun receiver.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.large),
              Text('Filter reservasi', style: theme.textTheme.titleLarge),
              const SizedBox(height: AppSpacing.medium),
              DropdownButtonFormField<String>(
                key: ValueKey('role-${_role ?? 'all'}'),
                initialValue: _role ?? '',
                decoration: const InputDecoration(labelText: 'Peran'),
                items: const [
                  DropdownMenuItem(value: '', child: Text('Semua peran')),
                  DropdownMenuItem(value: 'provider', child: Text('Provider')),
                  DropdownMenuItem(value: 'receiver', child: Text('Receiver')),
                ],
                onChanged: (value) => _updateFilters(role: value ?? ''),
              ),
              const SizedBox(height: AppSpacing.small),
              DropdownButtonFormField<String>(
                key: ValueKey('status-${_status ?? 'all'}'),
                initialValue: _status ?? '',
                decoration: const InputDecoration(labelText: 'Status'),
                items: const [
                  DropdownMenuItem(value: '', child: Text('Semua status')),
                  DropdownMenuItem(value: 'PENDING', child: Text('Menunggu')),
                  DropdownMenuItem(value: 'ACCEPTED', child: Text('Diterima')),
                  DropdownMenuItem(value: 'REJECTED', child: Text('Ditolak')),
                  DropdownMenuItem(
                    value: 'CANCELLED',
                    child: Text('Dibatalkan'),
                  ),
                ],
                onChanged: (value) => _updateFilters(status: value ?? ''),
              ),
              const SizedBox(height: AppSpacing.small),
              DropdownButtonFormField<String>(
                key: ValueKey('source-${_sourceType ?? 'all'}'),
                initialValue: _sourceType ?? '',
                decoration: const InputDecoration(labelText: 'Jenis pengajuan'),
                items: const [
                  DropdownMenuItem(value: '', child: Text('Claim & penawaran')),
                  DropdownMenuItem(
                    value: 'LISTING_CLAIM',
                    child: Text('Claim listing'),
                  ),
                  DropdownMenuItem(
                    value: 'REQUEST_OFFER',
                    child: Text('Penawaran request'),
                  ),
                ],
                onChanged: (value) => _updateFilters(sourceType: value ?? ''),
              ),
              const SizedBox(height: AppSpacing.large),
              if (_viewerError != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.medium),
                  child: Text(
                    'Identitas sesi belum dapat diverifikasi. Aksi reservasi '
                    'mungkin tidak tersedia. $_viewerError',
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
              if (_loading && _pageData == null)
                const Padding(
                  padding: EdgeInsets.all(AppSpacing.extraLarge),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_loadError != null)
                MessageView(
                  icon: Icons.cloud_off_outlined,
                  message: _loadError is ApiException
                      ? (_loadError as ApiException).displayMessage
                      : describeError(_loadError!),
                  onRetry: _sessionExpired
                      ? (widget.onSignIn == null ? null : _signInAndReload)
                      : _load,
                  retryLabel: _sessionExpired ? 'Masuk kembali' : 'Coba lagi',
                )
              else if (_pageData != null && _pageData!.results.isEmpty) ...[
                MessageView(
                  icon: Icons.handshake_outlined,
                  message:
                      'Belum ada reservasi. Ajukan claim pada listing atau '
                      'tawarkan resource ke request untuk memulai.',
                ),
                const SizedBox(height: AppSpacing.large),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpacing.small,
                  children: [
                    FilledButton.icon(
                      onPressed: widget.onBrowseListings,
                      icon: const Icon(Icons.inventory_2_outlined),
                      label: const Text('Cari listing'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _openOfferForm,
                      icon: const Icon(Icons.volunteer_activism_outlined),
                      label: const Text('Tawarkan ke request'),
                    ),
                  ],
                ),
              ] else if (_pageData != null) ...[
                Text(
                  '${_pageData!.count} reservasi',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.medium),
                for (final reservation in _pageData!.results) ...[
                  ReservationCard(
                    reservation: reservation,
                    viewerId: _viewer?.id,
                    onTap: () => _openDetail(reservation),
                  ),
                  const SizedBox(height: AppSpacing.medium),
                ],
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    OutlinedButton(
                      onPressed: _page > 1
                          ? () {
                              setState(() => _page--);
                              _load();
                            }
                          : null,
                      child: const Text('Sebelumnya'),
                    ),
                    Text('Halaman $_page'),
                    OutlinedButton(
                      onPressed: _pageData!.next != null
                          ? () {
                              setState(() => _page++);
                              _load();
                            }
                          : null,
                      child: const Text('Berikutnya'),
                    ),
                  ],
                ),
              ],
              ?widget.footer,
            ],
          ),
        ),
      ),
    );
  }
}
