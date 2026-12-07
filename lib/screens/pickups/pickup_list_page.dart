import 'package:flutter/material.dart';

import '../../api/api_client.dart';
import '../../api/api_exception.dart';
import '../../models/pickup.dart';
import '../../models/reservation.dart';
import '../../models/user_ref.dart';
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
  });

  final PickupService? pickupService;
  final ReservationService? reservationService;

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
  UserRef? _viewer;
  Object? _loadError;
  String? _scheduleLoadError;
  bool _loading = true;
  bool _loadingSchedules = false;
  int _page = 1;
  PickupStatus? _status;
  PickupRole? _role;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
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
      if (!mounted) return;
      setState(() => _pickupPage = page);

      if (_role != PickupRole.receiver) {
        setState(() => _loadingSchedules = true);
        try {
          final viewer = await _reservationService.currentViewer();
          if (!mounted) return;
          _viewer = viewer;
          if (viewer != null) {
            final accepted = await _reservationService.list(
              role: 'provider',
              status: 'ACCEPTED',
              pageSize: 100,
            );
            if (!mounted) return;
            setState(() => _reservationsToSchedule = accepted.results
                .where((reservation) => reservation.pickup == null)
                .toList(growable: false));
          } else {
            setState(() => _reservationsToSchedule = const []);
          }
        } on ApiException catch (error) {
          if (mounted) {
            setState(() {
              if (error.isUnauthenticated) {
                _loadError = error;
              } else {
                _scheduleLoadError = error.displayMessage;
              }
            });
          }
        } on FormatException catch (error) {
          if (mounted) setState(() => _scheduleLoadError = error.message);
        } finally {
          if (mounted) setState(() => _loadingSchedules = false);
        }
      } else {
        setState(() {
          _reservationsToSchedule = const [];
          _loadingSchedules = false;
        });
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _loadError = error);
    } on FormatException catch (error) {
      if (mounted) setState(() => _loadError = error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openSchedule(Reservation reservation) async {
    final snapshot = reservation.acceptedSnapshot;
    final deadline = DateTime.tryParse(snapshot?.resourceDeadline ?? '');
    final viewer = _viewer;
    if (snapshot == null || deadline == null || viewer == null) return;

    await Navigator.push<Pickup>(context, MaterialPageRoute(
      builder: (_) => SchedulePickupPage(
        reservationId: reservation.id,
        currentUserId: viewer.id,
        providerId: reservation.provider.id,
        receiverId: reservation.receiver.id,
        reservationStatus: reservation.status,
        pickupExists: reservation.pickup != null,
        contactsReady: reservation.contact?.whatsappNumber?.isNotEmpty == true ||
            reservation.contact?.whatsappUrl?.isNotEmpty == true,
        resourceDeadline: deadline,
        location: snapshot.location ?? const {},
        pickupService: _pickupService,
        reservationService: _reservationService,
      ),
    ));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final pickups = _pickupPage?.results ?? const <Pickup>[];
    final colors = Theme.of(context).colorScheme;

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
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            fontFamily: 'Silkscreen',
            color: colors.primary,
            fontWeight: FontWeight.w400,
            fontVariations: const [FontVariation.weight(400)],
            letterSpacing: 2.16,
          ),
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
            setState(() { _status = value; _page = 1; });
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
            setState(() { _role = value; _page = 1; });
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
            onRetry: _load,
          )
        else if (pickups.isEmpty)
          _emptyState(context)
        else
          ...pickups.map(
            (pickup) => Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.large),
              child: _pickupCard(context, pickup),
            ),
          ),
        if (!_loading && _loadError == null) ...[
          const SizedBox(height: AppSpacing.small),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            OutlinedButton(
              onPressed: _pickupPage?.previous == null || _page <= 1
                  ? null
                  : () { setState(() => _page--); _load(); },
              child: const Text('Sebelumnya'),
            ),
            Text('Halaman $_page', style: Theme.of(context).textTheme.bodyMedium),
            OutlinedButton(
              onPressed: _pickupPage?.next == null
                  ? null
                  : () { setState(() => _page++); _load(); },
              child: const Text('Berikutnya'),
            ),
          ]),
        ],
        if (_role != PickupRole.receiver) ...[
          const SizedBox(height: AppSpacing.extraLarge),
          Text('Reservasi siap dijadwalkan', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: AppSpacing.medium),
          if (_loadingSchedules)
            const Center(child: CircularProgressIndicator())
          else if (_scheduleLoadError != null)
            MessageView(
              icon: Icons.cloud_off_outlined,
              message: _scheduleLoadError!,
              onRetry: _load,
            )
          else if (_reservationsToSchedule.isEmpty)
            Text('Tidak ada reservasi provider yang menunggu jadwal pickup.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant))
          else
            ..._reservationsToSchedule.map((reservation) => Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.medium),
              child: _scheduleCard(context, reservation),
            )),
        ],
        const SizedBox(height: 44),
        Text(
          'Pembayaran dan koordinasi dilakukan langsung antara peserta.',
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: AppSpacing.small),
        Text(
          '© ${DateTime.now().year} Food Rescue',
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: colors.onSurfaceVariant),
        ),
        ],
      ),
    );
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
        children: [
          const Icon(Icons.event_busy_outlined, size: 34),
          const SizedBox(height: AppSpacing.medium),
          Text(
            'Belum ada pickup',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              fontSize: 20,
              height: 1.4,
              fontWeight: FontWeight.w600,
              fontVariations: const [FontVariation.weight(600)],
            ),
          ),
          const SizedBox(height: AppSpacing.small),
          Text(
            'Pickup yang terkait dengan akunmu akan muncul di sini.',
            style: Theme.of(context).textTheme.bodyLarge,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
  );

  Widget _scheduleCard(BuildContext context, Reservation reservation) {
    final snapshot = reservation.acceptedSnapshot;
    final colors = Theme.of(context).colorScheme;
    final title = snapshot?.title ?? snapshot?.category ?? 'Resource reservasi';
    final quantity = snapshot?.quantity == null
        ? null
        : '${snapshot!.quantity} ${snapshot.unit ?? ''}'.trim();
    return Card(child: Padding(
      padding: const EdgeInsets.all(AppSpacing.large),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('RSV-${reservation.id.toString().padLeft(3, '0')}',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: colors.onSurfaceVariant)),
        const SizedBox(height: AppSpacing.small),
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        if (quantity != null) ...[
          const SizedBox(height: AppSpacing.small),
          Text(quantity, style: Theme.of(context).textTheme.bodyMedium),
        ],
        const SizedBox(height: AppSpacing.medium),
        SizedBox(width: double.infinity, child: FilledButton(
          onPressed: _viewer == null || snapshot?.resourceDeadline == null
              ? null : () => _openSchedule(reservation),
          child: const Text('Atur pickup'),
        )),
      ]),
    ));
  }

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
