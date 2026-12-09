import 'package:flutter/material.dart';
import 'package:cookie_jar/cookie_jar.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../api/api_client.dart';
import '../../api/api_exception.dart';
import '../../data/food_rescue_api.dart';
import '../../models/pickup.dart';
import '../../models/reservation.dart';
import '../../models/user_ref.dart';
import '../../services/pickup_service.dart';
import '../../services/request_service.dart';
import '../../services/reservation_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/status_badge.dart';
import 'edit_pickup_instructions_page.dart';
import 'pickup_formatters.dart';
import 'pickup_navigation_menu.dart';
import 'pickup_role.dart';
import '../account_page.dart';
import '../request_board_page.dart';
import '../reservations/reservation_detail_page.dart';
import '../reservations/reservation_inbox_page.dart';
import '../reservations/reservation_widgets.dart' show MessageView;
import '../supply_listing_page.dart';
import 'pickup_list_page.dart';

class PickupDetailPage extends StatefulWidget {
  const PickupDetailPage({
    super.key,
    required this.pickup,
    this.pickupService,
    this.reservationService,
    this.onContactCounterparty,
    this.onOpenLocation,
    this.onNavigate,
    this.onAccount,
  });

  final Pickup pickup;
  final PickupService? pickupService;
  final ReservationService? reservationService;
  final VoidCallback? onContactCounterparty;
  final VoidCallback? onOpenLocation;
  final ValueChanged<String>? onNavigate;
  final VoidCallback? onAccount;

  @override
  State<PickupDetailPage> createState() => _PickupDetailPageState();
}

class _PickupDetailPageState extends State<PickupDetailPage> {
  late final ApiClient _client = ApiClient();
  late final PickupService _pickupService =
      widget.pickupService ?? PickupService(_client);
  late final ReservationService _reservationService =
      widget.reservationService ?? ReservationService(_client);

  late Pickup pickup = widget.pickup;
  Reservation? reservation;
  UserRef? _viewer;
  bool _loading = true;
  bool _busy = false;
  bool _menuOpen = false;
  Object? _loadError;
  String? _actionError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  PickupRole? get role {
    final userId = _viewer?.id;
    if (userId == null || reservation == null) return null;
    if (userId == reservation!.provider.id) return PickupRole.provider;
    if (userId == reservation!.receiver.id) return PickupRole.receiver;
    return null;
  }

  bool get canEditInstructions {
    final deadline = DateTime.tryParse(
      reservation?.acceptedSnapshot?.resourceDeadline ?? '',
    );
    return role == PickupRole.provider &&
        reservation?.status == ReservationStatus.accepted &&
        pickup.status == PickupStatus.scheduled &&
        deadline != null && DateTime.now().isBefore(deadline);
  }

  Future<void> _load() async {
    setState(() { _loading = true; _loadError = null; });
    try {
      final pickupId = widget.pickup.id;
      if (pickupId == null) throw const FormatException('ID pickup tidak tersedia.');
      final loadedPickup = await _pickupService.detail(pickupId);
      final loadedReservation = await _reservationService.detail(loadedPickup.reservationId);
      final viewer = await _reservationService.currentViewer();
      if (!mounted) return;
      setState(() {
        pickup = loadedPickup;
        reservation = loadedReservation;
        _viewer = viewer;
      });
    } on ApiException catch (error) {
      if (mounted) setState(() => _loadError = error);
    } on FormatException catch (error) {
      if (mounted) setState(() => _loadError = error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _refreshAfterAction(Pickup updated) async {
    if (mounted) setState(() => pickup = updated);
    final refreshedPickup = updated.id == null
        ? updated
        : await _pickupService.detail(updated.id!);
    final refreshedReservation = await _reservationService.detail(updated.reservationId);
    if (!mounted) return;
    setState(() {
      pickup = refreshedPickup;
      reservation = refreshedReservation;
      _actionError = null;
    });
  }

  Future<void> _performAction(Future<Pickup> Function() action) async {
    setState(() { _busy = true; _actionError = null; });
    try {
      final updated = await action();
      await _refreshAfterAction(updated);
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          if (error.isUnauthenticated) {
            _loadError = error;
          } else {
            _actionError = error.displayMessage;
          }
        });
      }
    } on FormatException catch (error) {
      if (mounted) setState(() => _actionError = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isProvider = role == PickupRole.provider;
    final isReceiver = role == PickupRole.receiver;
    final isScheduled = pickup.status == PickupStatus.scheduled;
    final location = pickupLocationLabel(pickup.location);
    final terms = reservation?.acceptedSnapshot;
    final deadline = DateTime.tryParse(terms?.resourceDeadline ?? '');
    final beforeDeadline = deadline != null && DateTime.now().isBefore(deadline);
    final eligibleReservation = reservation?.status == ReservationStatus.accepted;
    final canConfirmReceipt = isReceiver && eligibleReservation && isScheduled &&
        beforeDeadline;
    final canMarkNoShow = isProvider && eligibleReservation && isScheduled &&
        DateTime.now().isAfter(pickup.scheduledAt) && beforeDeadline;
    final canExplainNoShow = isProvider && eligibleReservation && isScheduled &&
        !DateTime.now().isAfter(pickup.scheduledAt) && beforeDeadline;
    final canCancel = role != null && eligibleReservation && isScheduled && beforeDeadline;

    if (_loading) {
      return Scaffold(
        appBar: _appHeader(context),
        body: Column(children: [
          if (_menuOpen)
            PickupNavigationMenu(
              destinations: _moduleDestinations,
              onSelected: _onMenuDestination,
            ),
          const Expanded(child: Center(child: CircularProgressIndicator())),
        ]),
      );
    }
    if (_loadError != null) {
      final message = _loadError is ApiException
          ? (_loadError as ApiException).displayMessage
          : (_loadError as FormatException).message;
      return Scaffold(
        appBar: _appHeader(context),
        body: Column(children: [
          if (_menuOpen)
            PickupNavigationMenu(
              destinations: _moduleDestinations,
              onSelected: _onMenuDestination,
            ),
          Expanded(child: MessageView(
            icon: Icons.cloud_off_outlined,
            message: message,
            onRetry: _load,
          )),
        ]),
      );
    }
    return Scaffold(
      appBar: _appHeader(context),
      body: Column(children: [
        if (_menuOpen)
          PickupNavigationMenu(
            destinations: _moduleDestinations,
            onSelected: _onMenuDestination,
          ),
        Expanded(child: ListView(padding: const EdgeInsets.all(AppSpacing.pageInset), children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => Navigator.of(context).pop(),
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
            ),
            icon: const Icon(Icons.arrow_back, size: 16),
            label: const Text('Pickup saya'),
          ),
        ),
        const SizedBox(height: AppSpacing.extraLarge),
        Text(_heading, style: Theme.of(context).textTheme.headlineLarge),
        const SizedBox(height: AppSpacing.small),
        Text('RSV-${pickup.reservationId.toString().padLeft(3, '0')}'
            '${role == null ? '' : ' · Anda ${role!.label.toLowerCase()}'}',
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: colors.onSurfaceVariant)),
        const SizedBox(height: AppSpacing.medium),
        Align(alignment: Alignment.centerLeft, child: StatusBadge(
          label: pickupStatusLabel(pickup.status), tone: _tone,
        )),
        const SizedBox(height: AppSpacing.extraLarge),
        if (_actionError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.medium),
            child: Text(_actionError!, style: TextStyle(color: colors.error)),
          ),
        if (reservation != null) ...[
          _resourceSummary(context, reservation!, terms),
          const SizedBox(height: AppSpacing.extraLarge),
        ],
        _sectionCard(child: Padding(
          padding: const EdgeInsets.all(AppSpacing.large),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              pickupDateLabel(pickup.scheduledAt),
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                fontVariations: const [FontVariation.weight(700)],
              ),
            ),
            const SizedBox(height: AppSpacing.large),
            _value(context, 'Waktu pickup', '${_pickupTimeLabel(pickup.scheduledAt)} WIB'),
            const SizedBox(height: AppSpacing.large),
            _value(context, 'Lokasi', location),
            const SizedBox(height: AppSpacing.large),
            _value(context, 'Instruksi provider', pickup.instructions?.isNotEmpty == true
              ? pickup.instructions! : 'Tidak ada instruksi tambahan.'),
            const SizedBox(height: AppSpacing.large),
            if (pickup.status == PickupStatus.completed)
              _notice(context, 'Pickup selesai',
                'Receiver mengonfirmasi seluruh resource telah diterima.',
                backgroundColor: AppTheme.organic),
            if (pickup.status == PickupStatus.noShow)
              _notice(
                context,
                'Reservasi dibatalkan',
                'Pickup ditandai tidak hadir. Reservasi dibatalkan dan alokasi resource diperbarui.',
                backgroundColor: AppTheme.organic,
              ),
            if (pickup.status == PickupStatus.cancelled)
              _notice(
                context,
                'Reservasi dibatalkan',
                'Kesepakatan dibatalkan. Alokasi resource dilepas.',
                backgroundColor: AppTheme.organic,
              ),
            if (canConfirmReceipt)
              _primaryAction(context, 'Konfirmasi penerimaan', () => _confirmReceipt(context), disabled: _busy),
            if (canMarkNoShow)
              _dangerAction(context, 'Tandai tidak hadir', () => _markNoShow(context), disabled: _busy),
            if (isScheduled && canExplainNoShow) ...[
              const SizedBox(height: AppSpacing.small),
              Text(
                'Opsi tandai tidak hadir tersedia setelah waktu pickup terlewati.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
            if (isScheduled && reservation != null) ...[
              if (reservation!.contact?.whatsappUrl?.isNotEmpty == true ||
                  reservation!.contact?.whatsappNumber?.isNotEmpty == true) ...[
                const SizedBox(height: AppSpacing.large),
                _secondaryAction(
                  context,
                  'Hubungi ${isReceiver ? 'provider' : 'receiver'}',
                  widget.onContactCounterparty ?? _contactCounterparty,
                  disabled: _busy,
                ),
              ],
              const SizedBox(height: AppSpacing.large),
              _secondaryAction(context, 'Buka lokasi', widget.onOpenLocation ?? _openLocation,
                disabled: _busy),
              const SizedBox(height: AppSpacing.large),
              _secondaryAction(
                context,
                'Lihat reservasi',
                () => Navigator.of(context).push<void>(MaterialPageRoute(
                  builder: (_) => ReservationDetailPage(
                    id: reservation!.id,
                    service: _reservationService,
                  ),
                )),
                disabled: _busy,
              ),
              if (isProvider && canEditInstructions) ...[
                const SizedBox(height: AppSpacing.large),
                _secondaryAction(context, 'Edit instruksi pickup',
                  () => _editInstructions(context), disabled: _busy),
              ],
              if (canCancel) ...[
                const SizedBox(height: AppSpacing.medium),
                Center(child: TextButton(
                  onPressed: _busy ? null : () => _cancelReservation(context),
                  child: const Text('Batalkan reservasi'),
                )),
              ],
            ] else if (reservation != null &&
                (pickup.status == PickupStatus.cancelled ||
                    pickup.status == PickupStatus.noShow)) ...[
              // Terminal pickups still expose the reservation history, as on
              // the web detail page.
              const SizedBox(height: AppSpacing.large),
              _secondaryAction(context, 'Buka lokasi', widget.onOpenLocation ?? _openLocation,
                disabled: _busy),
              const SizedBox(height: AppSpacing.large),
              _secondaryAction(
                context,
                'Lihat reservasi',
                () => Navigator.of(context).push<void>(MaterialPageRoute(
                  builder: (_) => ReservationDetailPage(
                    id: reservation!.id,
                    service: _reservationService,
                  ),
                )),
                disabled: _busy,
              ),
            ] else if (reservation != null) ...[
              if (reservation!.contact?.whatsappUrl?.isNotEmpty == true ||
                  reservation!.contact?.whatsappNumber?.isNotEmpty == true) ...[
                const SizedBox(height: AppSpacing.medium),
                _secondaryAction(context, 'Hubungi ${isReceiver ? 'provider' : 'receiver'}',
                  widget.onContactCounterparty ?? _contactCounterparty, disabled: _busy),
              ],
              const SizedBox(height: AppSpacing.medium),
              _secondaryAction(context, 'Buka lokasi', widget.onOpenLocation ?? _openLocation,
                disabled: _busy),
              const SizedBox(height: AppSpacing.large),
              _secondaryAction(
                context,
                'Lihat reservasi',
                () => Navigator.of(context).push<void>(MaterialPageRoute(
                  builder: (_) => ReservationDetailPage(
                    id: reservation!.id,
                    service: _reservationService,
                  ),
                )),
                disabled: _busy,
              ),
            ],
            if (canConfirmReceipt && terms != null) ...[
              const SizedBox(height: AppSpacing.small),
              Text('Konfirmasi setelah seluruh ${_quantityLabel(terms)} diterima.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant)),
            ],
          ]),
        )),
        const SizedBox(height: 44),
        Text('Pembayaran dan koordinasi dilakukan langsung antara peserta.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant)),
        const SizedBox(height: AppSpacing.small),
        Text('© ${DateTime.now().year} Food Rescue',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant)),
        ])),
      ]),
    );
  }

  static const _moduleDestinations = ['Cari resource', 'Papan request'];

  Future<void> _contactCounterparty() async {
    final contact = reservation?.contact;
    final rawUrl = contact?.whatsappUrl;
    final number = contact?.whatsappNumber?.replaceAll(RegExp(r'\D'), '');
    final uri = rawUrl != null && rawUrl.isNotEmpty
        ? Uri.tryParse(rawUrl)
        : number == null || number.isEmpty
            ? null
            : Uri.https('wa.me', '/$number');
    await _openExternal(uri, 'Kontak WhatsApp tidak tersedia.');
  }

  Future<void> _openLocation() async {
    final latitude = num.tryParse(pickup.location['latitude']?.toString() ?? '');
    final longitude = num.tryParse(pickup.location['longitude']?.toString() ?? '');
    final uri = latitude != null && longitude != null
        ? Uri.parse('https://www.openstreetmap.org/?mlat=$latitude&mlon=$longitude#map=16/$latitude/$longitude')
        : Uri.https('www.openstreetmap.org', '/search', {
            'query': pickupLocationLabel(pickup.location),
          });
    await _openExternal(uri, 'Lokasi pickup tidak dapat dibuka.');
  }

  Future<void> _openExternal(Uri? uri, String errorMessage) async {
    var opened = false;
    try {
      if (uri != null && uri.hasScheme) {
        opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (error) {
      debugPrint('Gagal membuka tautan pickup: $error');
    }
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(errorMessage)),
      );
    }
  }

  void _onMenuDestination(String destination) {
    setState(() => _menuOpen = false);
    Navigator.of(context).popUntil((route) => route.isFirst);
    widget.onNavigate?.call(destination);
  }

  PickupModuleHeader _appHeader(BuildContext context) => PickupModuleHeader(
    onHome: () => Navigator.of(context).popUntil((route) => route.isFirst),
    onMenu: () => setState(() => _menuOpen = !_menuOpen),
    menuOpen: _menuOpen,
    onAccount: widget.onAccount,
    onAccountItemSelected: _routeAccountItem,
  );

  String get _heading => switch (pickup.status) {
    PickupStatus.scheduled => 'Pickup terjadwal',
    PickupStatus.completed => 'Pickup selesai',
    PickupStatus.noShow => 'Pickup tidak terlaksana',
    PickupStatus.cancelled => 'Pickup dibatalkan',
  };

  StatusBadgeTone get _tone => switch (pickup.status) {
    PickupStatus.scheduled || PickupStatus.completed => StatusBadgeTone.success,
    PickupStatus.noShow => StatusBadgeTone.danger,
    PickupStatus.cancelled => StatusBadgeTone.success,
  };

  Widget _value(BuildContext context, String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: Theme.of(context).textTheme.bodyMedium?.copyWith(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      )),
      const SizedBox(height: AppSpacing.extraSmall),
      Text(
        value,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w700,
          fontVariations: const [FontVariation.weight(700)],
        ),
      ),
    ],
  );

  Widget _sectionCard({required Widget child}) => Card(
    margin: EdgeInsets.zero,
    elevation: 0,
    color: Theme.of(context).colorScheme.surface,
    surfaceTintColor: Colors.transparent,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.control),
      side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
    ),
    child: child,
  );

  Widget _resourceSummary(
    BuildContext context,
    Reservation reservation,
    ReservationTerms? terms,
  ) {
    if (terms == null) return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;
    final resourceLocation = pickupLocationLabel(terms.location ?? pickup.location);
    final deadline = DateTime.tryParse(terms.resourceDeadline ?? '');
    final type = _supplyLabel(terms.resourceType ?? terms.category);
    final quantity = terms.quantity == null ? null :
      '${_quantityText(terms.quantity!)}${terms.unit == null ? '' : ' ${terms.unit}'}'
      '${terms.mode == null ? '' : ' · ${_supplyLabel(terms.mode)}'}';
    return _sectionCard(child: Padding(
      padding: const EdgeInsets.all(AppSpacing.large),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (type.isNotEmpty)
          Text(type, style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: colors.onSurfaceVariant)),
        if (terms.title != null) ...[
          const SizedBox(height: AppSpacing.small),
          Text(terms.title!, style: Theme.of(context).textTheme.titleLarge),
        ],
        if (terms.title != null || type.isNotEmpty)
          const SizedBox(height: AppSpacing.large),
        LayoutBuilder(
          builder: (context, constraints) {
            final provider = _value(
              context,
              'Provider',
              reservation.provider.displayName,
            );
            final receiver = _value(
              context,
              'Receiver',
              reservation.receiver.displayName,
            );
            if (constraints.maxWidth < 300) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  provider,
                  const SizedBox(height: AppSpacing.medium),
                  receiver,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: provider),
                const SizedBox(width: AppSpacing.medium),
                Expanded(child: receiver),
              ],
            );
          },
        ),
        if (quantity != null) ...[
          const SizedBox(height: AppSpacing.large),
          _value(context, 'Jumlah & cara berbagi', quantity),
        ],
        if (deadline != null) ...[
          const SizedBox(height: AppSpacing.large),
          _value(context, 'Batas konsumsi', pickupDateTimeLabel(deadline)),
        ],
        const SizedBox(height: AppSpacing.large),
        _value(context, 'Lokasi resource', resourceLocation),
        if (terms.condition != null) ...[
          const SizedBox(height: AppSpacing.large),
          _value(context, 'Kondisi resource', terms.condition!),
        ],
      ]),
    ));
  }

  String _quantityLabel(ReservationTerms terms) => terms.quantity == null
      ? 'resource'
      : '${_quantityText(terms.quantity!)}${terms.unit == null ? '' : ' ${terms.unit}'}';

  String _quantityText(String value) {
    if (!value.contains('.')) return value;
    return value.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  }

  String _supplyLabel(String? value) {
    if (value == null) return '';
    const labels = {
      'PACKAGED_FOOD_SURPLUS': 'Makanan kemasan',
      'COMPOSTABLE_FOOD_WASTE': 'Sisa organik',
      'DONATE': 'Donasi',
      'SELL': 'Jual',
    };
    return labels[value] ?? value.replaceAll('_', ' ');
  }

  String _pickupTimeLabel(DateTime value) {
    final jakarta = value.toUtc().add(const Duration(hours: 7));
    return '${jakarta.hour.toString().padLeft(2, '0')}.'
        '${jakarta.minute.toString().padLeft(2, '0')}';
  }

  Widget _notice(BuildContext context, String title, String body, {Color? backgroundColor}) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(AppSpacing.large),
    decoration: BoxDecoration(
      color: backgroundColor ?? Theme.of(context).colorScheme.secondaryContainer,
      borderRadius: BorderRadius.circular(AppRadius.control),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: AppSpacing.small),
      Text(body),
    ]),
  );

  Widget _primaryAction(BuildContext context, String label, VoidCallback action,
      {bool disabled = false}) => SizedBox(width: double.infinity,
    child: FilledButton(onPressed: disabled ? null : action, child: Text(label)));

  Widget _dangerAction(BuildContext context, String label, VoidCallback action,
      {bool disabled = false}) =>
      SizedBox(width: double.infinity, child: FilledButton(
        style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
        onPressed: disabled ? null : action, child: Text(label),
      ));

  Widget _secondaryAction(BuildContext context, String label, VoidCallback? action,
      {bool disabled = false}) => SizedBox(width: double.infinity,
        child: OutlinedButton(onPressed: disabled ? null : action, child: Text(label)));

  Future<void> _confirmReceipt(BuildContext context) async {
    final terms = reservation?.acceptedSnapshot;
    final body = terms == null
        ? 'Konfirmasi setelah seluruh resource diterima. Ini bukan verifikasi pembayaran.'
        : 'Konfirmasi setelah seluruh ${_quantityLabel(terms)} diterima. Pickup akan ditandai selesai. Ini bukan verifikasi pembayaran.';
    final confirmed = await _confirmDialog(
      context,
      title: 'Konfirmasi penerimaan?',
      body: body,
      confirmLabel: 'Ya, saya sudah menerima',
    );
    if (confirmed != true || !context.mounted) return;
    await _performAction(() => _pickupService.complete(pickup.id!));
  }

  Future<void> _markNoShow(BuildContext context) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const _NoShowDialog(),
    );
    if (reason == null || !context.mounted) return;
    await _performAction(() => _pickupService.noShow(id: pickup.id!, reason: reason));
  }

  Future<void> _cancelReservation(BuildContext context) async {
    final confirmed = await _confirmDialog(
      context,
      title: 'Batalkan reservasi?',
      body: 'Kesepakatan dan jadwal pickup yang belum selesai akan dibatalkan. Alokasi resource dilepas.',
      confirmLabel: 'Ya, batalkan',
      destructive: true,
    );
    if (confirmed == true && context.mounted) {
      setState(() { _busy = true; _actionError = null; });
      try {
        await _reservationService.cancel(
          id: pickup.reservationId,
          reason: 'Dibatalkan oleh peserta melalui halaman detail pickup.',
        );
        final refreshedPickup = await _pickupService.detail(pickup.id!);
        final refreshedReservation = await _reservationService.detail(pickup.reservationId);
        if (mounted) {
          setState(() {
            pickup = refreshedPickup;
            reservation = refreshedReservation;
          });
        }
      } on ApiException catch (error) {
        if (mounted) {
          setState(() {
            if (error.isUnauthenticated) {
              _loadError = error;
            } else {
              _actionError = error.displayMessage;
            }
          });
        }
      } on FormatException catch (error) {
        if (mounted) setState(() => _actionError = error.message);
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    }
  }

  Future<bool?> _confirmDialog(
    BuildContext context, {
    required String title,
    required String body,
    required String confirmLabel,
    bool destructive = false,
  }) => showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final theme = Theme.of(dialogContext);
      final colors = theme.colorScheme;
      return Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.dialog),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 350),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.extraLarge),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleLarge?.copyWith(fontSize: 20),
                ),
                const SizedBox(height: AppSpacing.medium),
                Text(body, style: theme.textTheme.bodyLarge),
                const SizedBox(height: AppSpacing.large),
                OutlinedButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Batal'),
                ),
                const SizedBox(height: AppSpacing.medium),
                FilledButton(
                  style: destructive
                      ? FilledButton.styleFrom(
                          backgroundColor: colors.error,
                          foregroundColor: colors.onError,
                        )
                      : null,
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: Text(confirmLabel),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );

  Future<void> _editInstructions(BuildContext context) async {
    final instructions = await Navigator.push<String>(context,
      MaterialPageRoute(builder: (_) => EditPickupInstructionsPage(
        pickup: pickup,
        reservation: reservation!,
        canEdit: canEditInstructions,
        onNavigate: widget.onNavigate,
        onAccount: widget.onAccount,
        onAccountItemSelected: _routeAccountItem,
      )),
    );
    if (instructions == null || !context.mounted) return;
    await _performAction(() => _pickupService.updateInstructions(
      id: pickup.id!, instructions: instructions.isEmpty ? null : instructions,
    ));
  }

  Future<CookieJar?> _accountCookieJar() async {
    if (kIsWeb) return null;
    final directory = await getApplicationSupportDirectory();
    return PersistCookieJar(storage: FileStorage('${directory.path}/cookies'));
  }

  Future<void> _routeAccountItem(String item) async {
    final navigator = Navigator.of(context);
    final cookies = await _accountCookieJar();
    final api = FoodRescueApi(FoodRescueApi.defaultBaseUrl, cookies);
    final routeClient = ApiClient(cookieJar: cookies);
    Json? user;
    try {
      user = await api.session();
    } on ApiFailure catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message)),
        );
      }
      return;
    }
    if (!mounted) return;

    if (item == 'Keluar') {
      try {
        await api.logout();
        user = null;
      } on ApiFailure catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(error.message)),
          );
        }
        return;
      }
    }

    final Widget page;
    final hasOwnScaffold = item == 'Profil saya' || item == 'Keluar';
    switch (item) {
      case 'Profil saya':
      case 'Keluar':
        page = AccountPage(api: api, user: user);
        break;
      case 'Supply saya':
      case 'Cari resource':
        page = SupplyListingPage(
          api: api,
          user: user,
          onLogin: () => navigator.push<Json>(
            MaterialPageRoute(builder: (_) => AccountPage(api: api)),
          ),
          onClaim: (listingId) => navigator.push<void>(MaterialPageRoute(
            builder: (_) => Scaffold(
              appBar: AppBar(title: const Text('Reservasi')),
              body: ReservationInboxPage(
                service: _reservationService,
                onBrowseListings: () => navigator.pop(),
              ),
            ),
          )),
        );
        break;
      case 'Request saya':
      case 'Papan request':
        page = RequestBoardPage(
          service: RequestService(routeClient),
          reservationService: ReservationService(routeClient),
          mine: item == 'Request saya',
          onBrowseListings: () => navigator.pop(),
        );
        break;
      case 'Reservasi':
        page = ReservationInboxPage(
          service: _reservationService,
          onBrowseListings: () => navigator.pop(),
        );
        break;
      case 'Pickup':
        page = PickupListPage(
          pickupService: _pickupService,
          reservationService: _reservationService,
        );
        break;
      default:
        return;
    }

    await navigator.pushReplacement<void, void>(MaterialPageRoute<void>(
      builder: (_) => hasOwnScaffold
          ? page
          : Scaffold(
              appBar: AppBar(title: Text(item)),
              body: page,
            ),
    ));
  }

}

class _NoShowDialog extends StatefulWidget {
  const _NoShowDialog();

  @override
  State<_NoShowDialog> createState() => _NoShowDialogState();
}

class _NoShowDialogState extends State<_NoShowDialog> {
  static const _maxReasonLength = 1000;

  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.pageInset,
        vertical: AppSpacing.extraLarge,
      ),
      backgroundColor: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.dialog),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 390,
          maxHeight: MediaQuery.sizeOf(context).height * 0.86,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.extraLarge),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tandai pickup tidak hadir?',
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  fontVariations: const [FontVariation.weight(700)],
                ),
              ),
              const SizedBox(height: AppSpacing.extraLarge),
              Text(
                'Jika receiver tidak hadir, pickup akan ditandai tidak hadir dan reservasi dibatalkan. Tindakan ini tidak dapat dibuka kembali.',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.extraLarge),
              Text(
                'Alasan no-show (wajib)',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.small),
              TextField(
                controller: _controller,
                maxLength: _maxReasonLength,
                minLines: 4,
                maxLines: 4,
                textAlignVertical: TextAlignVertical.top,
                onChanged: (_) => setState(() => _error = null),
                decoration: InputDecoration(
                  hintText: 'Jelaskan alasan receiver tercatat tidak hadir.',
                  errorText: _error,
                  counterText: '',
                  alignLabelWithHint: true,
                  contentPadding: const EdgeInsets.all(AppSpacing.medium),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.control),
                  ),
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '${_controller.text.length}/1.000 karakter',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.large),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Batal'),
                ),
              ),
              const SizedBox(height: AppSpacing.medium),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.error,
                    foregroundColor: colors.onError,
                  ),
                  onPressed: _submit,
                  child: const Text('Ya, tandai tidak hadir'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _submit() {
    final reason = _controller.text.trim();
    if (reason.isEmpty) {
      setState(() => _error = 'Alasan wajib diisi.');
      return;
    }
    Navigator.pop(context, reason);
  }
}
