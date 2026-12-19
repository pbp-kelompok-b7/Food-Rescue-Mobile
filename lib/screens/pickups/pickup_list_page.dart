import 'package:flutter/material.dart';

import '../../data/resource_updates.dart';

import '../../api/api_client.dart';
import '../../api/api_exception.dart';
import '../../models/pickup.dart';
import '../../models/reservation.dart';
import '../../services/pickup_service.dart';
import '../../services/reservation_service.dart';
import '../../theme/app_spacing.dart';
import '../reservations/reservation_widgets.dart' show MessageView;
import '../../widgets/status_badge.dart';
import 'pickup_detail_page.dart';
import 'pickup_formatters.dart';
import 'pickup_role.dart';
import 'schedule_pickup_page.dart';

class PickupListPage extends StatefulWidget {
  const PickupListPage({
    super.key,
    this.pickupService,
    this.reservationService,
    this.footer,
    this.onNavigate,
    this.onAccount,
    this.onSignIn,
  });

  final PickupService? pickupService;
  final ReservationService? reservationService;
  final Widget? footer;
  final ValueChanged<String>? onNavigate;
  final VoidCallback? onAccount;
  final Future<bool> Function()? onSignIn;

  @override
  State<PickupListPage> createState() => _PickupListPageState();
}

class _PickupListPageState extends State<PickupListPage> {
  late final ApiClient _client = ApiClient();
  late final PickupService _pickupService =
      widget.pickupService ?? PickupService(_client);
  late final ReservationService _reservationService =
      widget.reservationService ?? ReservationService(_client);

  PickupPageData? _pickupPage;
  List<Reservation> _reservationsToSchedule = const [];
  bool _hasSession = false;
  Object? _loadError;
  String? _scheduleLoadError;
  bool _loading = true;
  bool get _sessionExpired =>
      _loadError is ApiException &&
      (_loadError as ApiException).isUnauthenticated;
  bool _loadingSchedules = false;
  int _page = 1;
  int _loadGeneration = 0;
  PickupStatus? _status;
  PickupRole? _role;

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
      _scheduleLoadError = null;
    });
    try {
      final page = await _pickupService.list(
        role: _role?.name,
        status: _status,
        page: _page,
      );
      if (!_isCurrentLoad(generation)) return;
      setState(() => _pickupPage = page);

      setState(() => _loadingSchedules = true);
      try {
        final viewer = await _reservationService.currentViewer();
        if (!_isCurrentLoad(generation)) return;
        if (viewer == null) {
          throw ApiException(statusCode: 401, message: 'Sesi berakhir.');
        }
        _hasSession = true;
        _viewerId = viewer.id;
        _viewerHasWhatsapp = viewer.whatsappNumber?.trim().isNotEmpty == true;
        if (_role != PickupRole.receiver) {
          final accepted = await _reservationService.list(
            role: 'provider',
            status: 'ACCEPTED',
            pageSize: 100,
          );
          if (!_isCurrentLoad(generation)) return;
          setState(
            () => _reservationsToSchedule = accepted.results
                .where((reservation) => reservation.pickup == null)
                .toList(growable: false),
          );
        } else {
          setState(() => _reservationsToSchedule = const []);
        }
      } on ApiException catch (error) {
        if (_isCurrentLoad(generation)) {
          setState(() {
            if (error.isUnauthenticated) {
              _clearSessionData(error);
            } else {
              _scheduleLoadError = error.displayMessage;
            }
          });
        }
      } on FormatException catch (error) {
        if (_isCurrentLoad(generation)) {
          setState(() => _scheduleLoadError = error.message);
        }
      } finally {
        if (_isCurrentLoad(generation)) {
          setState(() => _loadingSchedules = false);
        }
      }
    } on ApiException catch (error) {
      if (_isCurrentLoad(generation)) {
        setState(() {
          if (error.isUnauthenticated) {
            _clearSessionData(error);
          } else {
            _loadError = error;
          }
        });
      }
    } on FormatException catch (error) {
      if (_isCurrentLoad(generation)) setState(() => _loadError = error);
    } finally {
      if (_isCurrentLoad(generation)) setState(() => _loading = false);
    }
  }

  bool _isCurrentLoad(int generation) =>
      mounted && generation == _loadGeneration;

  void _clearSessionData(ApiException error) {
    _loadError = error;
    _pickupPage = null;
    _reservationsToSchedule = const [];
    _hasSession = false;
    _viewerId = null;
    _viewerHasWhatsapp = false;
  }

  int? _viewerId;
  bool _viewerHasWhatsapp = false;

  @override
  Widget build(BuildContext context) {
    final pickups = _pickupPage?.results ?? const <Pickup>[];
    final colors = Theme.of(context).colorScheme;
    final canShowEmptyState =
        !_loading &&
        !_loadingSchedules &&
        _loadError == null &&
        _scheduleLoadError == null &&
        pickups.isEmpty &&
        _reservationsToSchedule.isEmpty &&
        _hasSession;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.pageInset,
          AppSpacing.extraLarge,
          AppSpacing.pageInset,
          AppSpacing.extraLarge,
        ),
        children: [
          Text(
            'PICKUP / FULFILLMENT',
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: colors.primary),
          ),
          const SizedBox(height: AppSpacing.small),
          Text(
            'Pickup saya',
            style: Theme.of(context).textTheme.headlineLarge?.copyWith(
              fontWeight: FontWeight.w700,
              fontVariations: const [FontVariation.weight(700)],
            ),
          ),
          const SizedBox(height: AppSpacing.small),
          Text(
            'Jadwal aktif dan riwayat pickup reservasi yang kamu ikuti.',
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpacing.extraLarge),
          _fieldLabel(context, 'Status pickup'),
          const SizedBox(height: AppSpacing.small),
          DropdownButtonFormField<PickupStatus?>(
            initialValue: _status,
            style: Theme.of(context).textTheme.bodyLarge,
            decoration: const InputDecoration(),
            items: [
              const DropdownMenuItem(value: null, child: Text('Semua status')),
              ...PickupStatus.values.map(
                (value) => DropdownMenuItem(
                  value: value,
                  child: Text(pickupStatusLabel(value)),
                ),
              ),
            ],
            onChanged: (value) {
              setState(() {
                _status = value;
                _page = 1;
              });
              _load();
            },
          ),
          const SizedBox(height: AppSpacing.large),
          _fieldLabel(context, 'Peran'),
          const SizedBox(height: AppSpacing.small),
          DropdownButtonFormField<PickupRole?>(
            initialValue: _role,
            style: Theme.of(context).textTheme.bodyLarge,
            decoration: const InputDecoration(),
            items: const [
              DropdownMenuItem(value: null, child: Text('Semua peran')),
              DropdownMenuItem(
                value: PickupRole.provider,
                child: Text('Provider'),
              ),
              DropdownMenuItem(
                value: PickupRole.receiver,
                child: Text('Receiver'),
              ),
            ],
            onChanged: (value) {
              setState(() {
                _role = value;
                _page = 1;
              });
              _load();
            },
          ),
          const SizedBox(height: AppSpacing.extraLarge),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Jadwal dan riwayat',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  fontVariations: const [FontVariation.weight(600)],
                ),
              ),
              Text(
                '${_pickupPage?.count ?? 0} pickup',
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: colors.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.large),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(AppSpacing.extraLarge),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_loadError != null)
            MessageView(
              icon: Icons.cloud_off_outlined,
              message: _loadError is ApiException
                  ? (_loadError as ApiException).displayMessage
                  : (_loadError as FormatException).message,
              onRetry: _sessionExpired
                  ? (widget.onSignIn == null ? null : _signInAndReload)
                  : _load,
              retryLabel: _sessionExpired ? 'Masuk kembali' : 'Coba lagi',
            )
          else if (canShowEmptyState)
            _emptyState(context)
          else if (pickups.isNotEmpty)
            ...pickups.map(
              (pickup) => Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.large),
                child: _pickupCard(context, pickup),
              ),
            ),
          if (!_loading &&
              _loadError == null &&
              _reservationsToSchedule.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.extraLarge),
            Text(
              'Reservasi menunggu jadwal pickup',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
                fontVariations: const [FontVariation.weight(600)],
              ),
            ),
            const SizedBox(height: AppSpacing.medium),
            ..._reservationsToSchedule.map(
              (reservation) => Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.large),
                child: _reservationScheduleCard(context, reservation),
              ),
            ),
          ],
          if (!_loadingSchedules && _scheduleLoadError != null) ...[
            const SizedBox(height: AppSpacing.medium),
            MessageView(
              icon: Icons.cloud_off_outlined,
              message: _scheduleLoadError!,
              onRetry: _load,
            ),
          ],
          if (!_loading && _loadError == null) ...[
            const SizedBox(height: AppSpacing.small),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                OutlinedButton(
                  onPressed: _pickupPage?.previous == null || _page <= 1
                      ? null
                      : () {
                          setState(() => _page--);
                          _load();
                        },
                  child: const Text('Sebelumnya'),
                ),
                Text(
                  'Halaman $_page',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                OutlinedButton(
                  onPressed: _pickupPage?.next == null
                      ? null
                      : () {
                          setState(() => _page++);
                          _load();
                        },
                  child: const Text('Berikutnya'),
                ),
              ],
            ),
            if (widget.footer case final Widget footer) ...[
              const SizedBox(height: AppSpacing.extraLarge),
              footer,
            ],
          ],
        ],
      ),
    );
  }

  Widget _reservationScheduleCard(
    BuildContext context,
    Reservation reservation,
  ) {
    final terms = reservation.acceptedSnapshot ?? reservation.terms;
    final location = terms.location ?? const <String, dynamic>{};
    final deadline =
        DateTime.tryParse(terms.resourceDeadline ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.large),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'RSV-${reservation.id.toString().padLeft(3, '0')}',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.small),
            Text(
              terms.title?.isNotEmpty == true
                  ? terms.title!
                  : 'Reservasi diterima',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.small),
            _info(context, 'Receiver', reservation.receiver.displayName),
            const SizedBox(height: AppSpacing.medium),
            _info(context, 'Lokasi pickup', pickupLocationLabel(location)),
            const SizedBox(height: AppSpacing.medium),
            _info(context, 'Batas konsumsi', pickupDateTimeLabel(deadline)),
            const SizedBox(height: AppSpacing.large),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _viewerId == null
                    ? null
                    : () => _openSchedulePage(reservation, location, deadline),
                child: const Text('Atur pickup'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openSchedulePage(
    Reservation reservation,
    Map<String, dynamic> location,
    DateTime deadline,
  ) async {
    await Navigator.of(context).push<Pickup>(
      MaterialPageRoute(
        builder: (_) => SchedulePickupPage(
          reservationId: reservation.id,
          currentUserId: _viewerId!,
          providerId: reservation.provider.id,
          receiverId: reservation.receiver.id,
          reservationStatus: reservation.status,
          pickupExists: reservation.pickup != null,
          contactsReady:
              _viewerHasWhatsapp &&
              reservation.contact?.whatsappNumber?.trim().isNotEmpty == true,
          resourceDeadline: deadline,
          location: location,
          terms: reservation.acceptedSnapshot ?? reservation.terms,
          providerName: reservation.provider.displayName,
          receiverName: reservation.receiver.displayName,
          receiverWhatsappUrl: reservation.contact?.whatsappUrl,
          pickupService: _pickupService,
          reservationService: _reservationService,
          onAccountItemSelected: widget.onNavigate,
          onNavigate: widget.onNavigate,
          onAccount: widget.onAccount,
        ),
      ),
    );
    if (mounted) await _load();
  }

  Widget _pickupCard(BuildContext context, Pickup pickup) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.large),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'RSV-${pickup.reservationId.toString().padLeft(3, '0')}',
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: colors.onSurfaceVariant),
                ),
                StatusBadge(
                  label: pickupStatusLabel(pickup.status),
                  tone: _tone(pickup.status),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.large),
            Text(
              'PICKUP-${pickup.id?.toString().padLeft(3, '0') ?? '—'}',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                fontVariations: const [FontVariation.weight(600)],
              ),
            ),
            const SizedBox(height: AppSpacing.large),
            _info(
              context,
              'Waktu pickup',
              pickupDateTimeLabel(pickup.scheduledAt),
            ),
            const SizedBox(height: AppSpacing.large),
            _info(context, 'Lokasi', pickupLocationLabel(pickup.location)),
            const SizedBox(height: AppSpacing.large),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () async {
                  await Navigator.push<void>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => PickupDetailPage(
                        pickup: pickup,
                        pickupService: _pickupService,
                        reservationService: _reservationService,
                        onNavigate: widget.onNavigate,
                        onAccount: widget.onAccount,
                      ),
                    ),
                  );
                  if (mounted) _load();
                },
                child: const Text('Lihat detail pickup'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyState(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.extraLarge),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.inventory_2_outlined,
            size: 40,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: AppSpacing.large),
          Text(
            'Belum ada pickup',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w600,
              fontVariations: const [FontVariation.weight(600)],
            ),
          ),
          const SizedBox(height: AppSpacing.medium),
          Text(
            'Pickup yang sudah dijadwalkan akan muncul di sini.',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ],
      ),
    ),
  );

  Widget _fieldLabel(BuildContext context, String label) => Text(
    label,
    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
      fontWeight: FontWeight.w600,
      fontVariations: const [FontVariation.weight(600)],
    ),
  );

  Widget _info(BuildContext context, String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
      const SizedBox(height: AppSpacing.extraSmall),
      Text(
        value,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w500,
          fontVariations: const [FontVariation.weight(500)],
        ),
      ),
    ],
  );

  StatusBadgeTone _tone(PickupStatus status) => switch (status) {
    PickupStatus.scheduled || PickupStatus.completed => StatusBadgeTone.success,
    PickupStatus.noShow => StatusBadgeTone.danger,
    PickupStatus.cancelled => StatusBadgeTone.neutral,
  };
}
