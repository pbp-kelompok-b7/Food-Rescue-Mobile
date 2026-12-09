// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../api/api_client.dart';
import '../../api/api_exception.dart';
import '../../models/reservation.dart';
import '../../models/user_ref.dart';
import '../../services/reservation_service.dart';
import '../../services/pickup_service.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/mobile_app_footer.dart';
import '../../widgets/mobile_app_header.dart';

import 'edit_reservation_page.dart';
import 'reservation_widgets.dart';
import '../pickups/schedule_pickup_page.dart';

typedef WhatsAppLauncher = Future<bool> Function(Uri uri);

class ReservationDetailPage extends StatefulWidget {
  const ReservationDetailPage({
    super.key,
    this.onNavigate,
    required this.id,
    this.service,
    this.onHome,
    this.onMenu,
    this.onAccount,
    this.whatsAppLauncher,
  });

  final int id;
  final ReservationService? service;
  final VoidCallback? onHome;
  final VoidCallback? onMenu;
  final VoidCallback? onAccount;
  final WhatsAppLauncher? whatsAppLauncher;

  final ValueChanged<String>? onNavigate;

  @override
  State<ReservationDetailPage> createState() => _ReservationDetailPageState();
}

class _ReservationDetailPageState extends State<ReservationDetailPage> {
  late final ReservationService _service =
      widget.service ?? ReservationService(ApiClient());

  Reservation? _reservation;
  UserRef? _viewer;
  Map<String, dynamic>? _latestListing;
  Object? _loadError;
  Object? _availabilityError;
  String? _viewerError;
  String? _actionError;
  bool _loading = true;
  String? _busyAction;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
      _availabilityError = null;
      _latestListing = null;
      _viewer = null;
      _viewerError = null;
      _actionError = null;
    });
    try {
      final reservation = await _service.detail(widget.id);
      if (!mounted) return;
      setState(() => _reservation = reservation);
      UserRef? viewer;
      try {
        viewer = await _service.currentViewer();
        if (mounted) setState(() => _viewer = viewer);
      } on ApiException catch (error) {
        if (mounted) setState(() => _viewerError = error.displayMessage);
      } on FormatException catch (error) {
        if (mounted) setState(() => _viewerError = error.message);
      }
      if (reservation.status == ReservationStatus.pending &&
          reservation.sourceType == SourceType.listingClaim &&
          reservation.listingId != null &&
          viewer?.id == reservation.provider.id) {
        try {
          final listing = await _service.fetchListing(reservation.listingId!);
          if (mounted) setState(() => _latestListing = listing);
        } on ApiException catch (error) {
          if (mounted) setState(() => _availabilityError = error);
        } on FormatException catch (error) {
          if (mounted) setState(() => _availabilityError = error);
        }
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _loadError = error);
    } on FormatException catch (error) {
      if (mounted) setState(() => _loadError = error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<String?> _askReason(String title, String prompt) async {
    final controller = TextEditingController();
    String? errorText;
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, updateDialog) => AlertDialog(
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(prompt),
              const SizedBox(height: AppSpacing.medium),
              TextField(
                controller: controller,
                autofocus: true,
                maxLength: 1000,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'Alasan',
                  errorText: errorText,
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Kembali'),
            ),
            FilledButton(
              onPressed: () {
                final value = controller.text.trim();
                if (value.isEmpty) {
                  updateDialog(() => errorText = 'Alasan wajib diisi.');
                } else {
                  Navigator.pop(dialogContext, value);
                }
              },
              child: const Text('Lanjutkan'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    return result;
  }

  Future<void> _runAction(
    String action,
    Future<Reservation> Function(Reservation reservation) operation,
  ) async {
    final reservation = _reservation;
    if (reservation == null || _busyAction != null) return;
    setState(() {
      _busyAction = action;
      _actionError = null;
    });
    try {
      await operation(reservation);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Reservasi berhasil diperbarui.')),
        );
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _actionError = error.displayMessage);
      if (error.statusCode == 409) await _load();
    } finally {
      if (mounted) setState(() => _busyAction = null);
    }
  }

  Future<void> _accept() async {
    await _runAction(
      'accept',
      (latest) =>
          _service.accept(id: latest.id, expectedVersion: latest.version),
    );
  }

  Future<void> _reject() async {
    final reason = await _askReason(
      'Tolak pengajuan',
      'Jelaskan alasan penolakan agar tercatat pada riwayat reservasi.',
    );
    if (reason == null || !mounted) return;
    await _runAction(
      'reject',
      (latest) => _service.reject(
        id: latest.id,
        reason: reason,
        expectedVersion: latest.version,
      ),
    );
  }

  Future<void> _cancel() async {
    final reason = await _askReason(
      'Batalkan reservasi',
      'Alokasi akan dilepas. Sumber yang sudah ditutup atau kedaluwarsa '
          'tidak otomatis dibuka kembali.',
    );
    if (reason == null || !mounted) return;
    await _runAction(
      'cancel',
      (latest) => _service.cancel(id: latest.id, reason: reason),
    );
  }

  Future<void> _openCounterpartyWhatsApp(
    Reservation reservation,
    String number,
  ) async {
    final digits = number.replaceAll(RegExp(r'\D'), '');
    if (!RegExp(r'^[1-9]\d{7,14}$').hasMatch(digits)) {
      _showContactError('Nomor WhatsApp rekan transaksi tidak valid.');
      return;
    }

    final uri = Uri.https('wa.me', '/$digits', {
      'text':
          'Halo, saya ingin berkoordinasi terkait reservasi '
          '${reservationReference(reservation.id)}.',
    });
    try {
      final launched = widget.whatsAppLauncher == null
          ? await launchUrl(uri, mode: LaunchMode.externalApplication)
          : await widget.whatsAppLauncher!(uri);
      if (!launched) {
        _showContactError(
          'WhatsApp tidak dapat dibuka. Kamu masih bisa menyalin nomornya.',
        );
      }
    } on PlatformException {
      _showContactError(
        'WhatsApp tidak dapat dibuka. Kamu masih bisa menyalin nomornya.',
      );
    }
  }

  Future<void> _copyWhatsAppNumber(String number) async {
    await Clipboard.setData(ClipboardData(text: number));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Nomor WhatsApp disalin.')));
  }

  void _showContactError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _revise(Reservation reservation) async {
    final updated = await Navigator.of(context).push<Reservation>(
      MaterialPageRoute(
        builder: (_) =>
            EditReservationPage(reservation: reservation, service: _service),
      ),
    );
    if (updated != null && mounted) await _load();
  }

  Widget _sectionCard({
    required BuildContext context,
    required String title,
    required List<Widget> children,
    EdgeInsetsGeometry padding = const EdgeInsets.all(AppSpacing.large),
  }) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      color: theme.colorScheme.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.control),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: theme.textTheme.titleLarge?.copyWith(fontSize: 20),
            ),
            const SizedBox(height: AppSpacing.medium),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _detailRow(String label, String? value) {
    if (value == null || value.trim().isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.medium),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.extraSmall),
          Text(value, style: theme.textTheme.bodyLarge),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reservation = _reservation;

    return Scaffold(
      appBar: MobileAppHeader(
        onHome:
            widget.onHome ??
            () {
              Navigator.of(context).maybePop();
            },
        onMenu:
            widget.onMenu ??
            () {
              Navigator.of(context).maybePop();
            },
        onAccount: widget.onAccount,
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: _loading && reservation == null
                ? const Center(child: CircularProgressIndicator())
                : _loadError != null
                ? MessageView(
                    icon: Icons.cloud_off_outlined,
                    message: describeError(_loadError!),
                    onRetry: _load,
                  )
                : reservation == null
                ? MessageView(
                    icon: Icons.error_outline,
                    message: 'Data reservasi tidak tersedia.',
                    onRetry: _load,
                  )
                : _buildReservation(context, reservation, theme),
          ),
        ),
      ),
    );
  }

  Widget _buildReservation(
    BuildContext context,
    Reservation reservation,
    ThemeData theme,
  ) {
    final viewerId = _viewer?.id;
    final isParticipant =
        viewerId == reservation.provider.id ||
        viewerId == reservation.receiver.id;
    final isSubmitter = viewerId == reservation.submittedById;
    final isApprover = reservationViewerIsApprover(reservation, viewerId);
    final isPending = reservation.status == ReservationStatus.pending;
    final terms = reservation.acceptedSnapshot ?? reservation.terms;
    final location = terms.location;
    final pickup = reservation.pickup;
    final whatsappReadiness = _viewerError != null
        ? 'Status belum dapat diverifikasi'
        : _viewer == null
        ? 'Status belum tersedia'
        : _viewer!.whatsappNumber?.trim().isNotEmpty == true
        ? 'Nomor sudah terisi'
        : 'Nomor belum diisi';
    final title = reservation.status == ReservationStatus.accepted
        ? 'Kesepakatan diterima'
        : isPending && isApprover
        ? reservation.sourceType == SourceType.listingClaim
              ? 'Tinjau claim'
              : 'Tinjau penawaran'
        : 'Detail reservasi';
    final role = viewerId == reservation.provider.id
        ? 'Anda provider'
        : viewerId == reservation.receiver.id
        ? 'Anda receiver'
        : null;
    final quantity = formatDecimal(terms.quantity);
    final unit = terms.unit ?? '';
    final quantityAndMode = [
      '$quantity $unit'.trim(),
      terms.mode == 'SELL'
          ? 'Jual · ${formatPrice(terms.unitPrice)} / $unit'
          : 'Donasi',
    ].join(' · ');
    final subtitleLines = <String>[
      [
        reservationReference(reservation.id),
        if (reservation.status == ReservationStatus.accepted)
          reservationSourceLabel(reservation.sourceType),
        ?role,
      ].join(' · '),
      [
        terms.title?.isNotEmpty == true
            ? terms.title!
            : reservationSourceLabel(reservation.sourceType),
        quantityAndMode,
      ].where((value) => value.isNotEmpty).join(' · '),
    ];
    final canCancel =
        isParticipant &&
        (isPending ||
            (reservation.status == ReservationStatus.accepted &&
                pickup?.status != 'COMPLETED'));

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.pageInset,
          vertical: AppSpacing.extraLarge,
        ),
        children: [
          InkWell(
            onTap: () {
              Navigator.of(context).maybePop();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(
                vertical: AppSpacing.extraSmall,
              ),
              child: Text(
                '← Reservasi saya',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.medium),
          Text(
            title,
            style: theme.textTheme.headlineMedium?.copyWith(fontSize: 22),
          ),
          const SizedBox(height: AppSpacing.small),
          Text(
            subtitleLines.join('\n'),
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.medium),
          Align(
            alignment: Alignment.centerLeft,
            child: reservationStatusBadge(reservation.status),
          ),
          const SizedBox(height: AppSpacing.large),
          if (isPending && isApprover)
            _sectionCard(
              context: context,
              title: '${_submitter(reservation).displayName} mengajukan',
              children: [
                _detailRow('Jumlah yang diminta', '$quantity $unit'),
                if (reservation.sourceType == SourceType.listingClaim)
                  _detailRow(
                    'Jumlah tersedia saat ini',
                    _latestListing?['quantity_available'] == null
                        ? (_availabilityError == null
                              ? 'Memuat stok terbaru…'
                              : 'Stok terbaru tidak tersedia.')
                        : '${formatDecimal(_latestListing!['quantity_available'].toString())} $unit',
                  ),
                if (_availabilityError != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.medium),
                    child: Text(
                      describeError(_availabilityError!),
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ),
                _detailRow(
                  'Tanggal pengajuan',
                  formatDateTime(reservation.createdAt),
                ),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _busyAction == null ? _accept : null,
                    child: Text(
                      _busyAction == 'accept'
                          ? 'Memproses…'
                          : 'Terima ${reservation.sourceType == SourceType.listingClaim ? 'claim' : 'penawaran'}',
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.small),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: _busyAction == null ? _reject : null,
                    child: Text(
                      'Tolak ${reservation.sourceType == SourceType.listingClaim ? 'claim' : 'penawaran'}',
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.small),
                Text(
                  'Jika diterima, $quantity $unit dialokasikan dan kamu bisa mencatat jadwal pickup.',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.small),
                Text(
                  'Kontak belum tersedia.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (_actionError != null) ...[
                  const SizedBox(height: AppSpacing.medium),
                  Text(
                    _actionError!,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ],
              ],
              padding: const EdgeInsets.all(AppSpacing.extraLarge),
            ),
          if (reservation.status == ReservationStatus.accepted)
            _acceptedActions(
              context,
              reservation,
              isReceiver: viewerId == reservation.receiver.id,
              canCancel: canCancel,
              whatsappReadiness: whatsappReadiness,
            ),
          if (isPending && isSubmitter)
            _sectionCard(
              context: context,
              title: 'Tindakan',
              children: [
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonal(
                    onPressed: _busyAction == null
                        ? () => _revise(reservation)
                        : null,
                    child: const Text('Ubah jumlah'),
                  ),
                ),
                if (canCancel) ...[
                  const SizedBox(height: AppSpacing.small),
                  Center(
                    child: TextButton(
                      onPressed: _busyAction == null ? _cancel : null,
                      child: const Text('Batalkan reservasi'),
                    ),
                  ),
                ],
                if (_actionError != null) ...[
                  const SizedBox(height: AppSpacing.medium),
                  Text(
                    _actionError!,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ],
              ],
            ),
          if (reservation.status == ReservationStatus.rejected ||
              reservation.status == ReservationStatus.cancelled)
            _sectionCard(
              context: context,
              title: reservationStatusLabel(reservation.status),
              children: [
                if (reservation.reason?.isNotEmpty == true)
                  Text(reservation.reason!),
                _detailRow('Dibuat', formatDateTime(reservation.createdAt)),
              ],
            ),
          const SizedBox(height: AppSpacing.large),
          ReservationAgreementSummary(
            reference:
                '${_sourceReference(reservation)} · ${terms.category ?? terms.resourceType ?? 'Resource'}',
            title: terms.title?.isNotEmpty == true
                ? terms.title!
                : reservationSourceLabel(reservation.sourceType),
            provider: reservation.provider.displayName,
            receiver: reservation.receiver.displayName,
            quantityAndMode: quantityAndMode,
            totalPrice: terms.mode == 'SELL' && terms.totalPrice != null
                ? formatPrice(terms.totalPrice)
                : null,
            deadline: terms.resourceDeadline == null
                ? null
                : formatDateTime(DateTime.tryParse(terms.resourceDeadline!)),
            location: location == null
                ? null
                : [location['label']?.toString(), location['area']?.toString()]
                      .whereType<String>()
                      .where((value) => value.isNotEmpty)
                      .join(', '),
            condition: [
              terms.packagingStatus,
              terms.condition,
              terms.storageNotes,
              terms.allergenNotes,
            ].whereType<String>().where((value) => value.isNotEmpty).join(' '),
            description: terms.description,
          ),
          if (pickup != null) ...[
            const SizedBox(height: AppSpacing.large),
            _sectionCard(
              context: context,
              title: 'Detail pickup',
              children: [
                _detailRow('Status', _pickupStatusLabel(pickup.status)),
                _detailRow('Jadwal', formatDateTime(pickup.scheduledAt)),
                _detailRow(
                  'Lokasi pickup',
                  pickup.location?['area']?.toString() ??
                      pickup.location?['label']?.toString(),
                ),
                _detailRow('Instruksi', pickup.instructions),
                Text(
                  'Penyelesaian pickup mencatat penerimaan resource, bukan bukti pembayaran.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ],
          if (_viewerError != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.medium),
              child: Text(
                'Identitas sesi belum dapat diverifikasi. Aksi reservasi mungkin tidak tersedia. $_viewerError',
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
          if (_loading) const LinearProgressIndicator(),
          if (_loadError != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.medium),
              child: Text(
                describeError(_loadError!),
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
          if (isPending && canCancel && !isSubmitter) ...[
            const SizedBox(height: AppSpacing.large),
            Center(
              child: TextButton(
                onPressed: _busyAction == null ? _cancel : null,
                child: const Text('Batalkan reservasi'),
              ),
            ),
          ],
          const TransactionFooter(),
        ],
      ),
    );
  }

  UserRef _submitter(Reservation reservation) =>
      reservation.submittedById == reservation.provider.id
      ? reservation.provider
      : reservation.receiver;

  String _sourceReference(Reservation reservation) {
    final id = reservation.sourceType == SourceType.listingClaim
        ? reservation.listingId
        : reservation.requestId;
    final prefix = reservation.sourceType == SourceType.listingClaim
        ? 'SUP'
        : 'REQ';
    return '$prefix-${(id ?? reservation.id).toString().padLeft(3, '0')}';
  }

  String _pickupStatusLabel(String status) => switch (status) {
    'SCHEDULED' => 'Terjadwal',
    'COMPLETED' => 'Selesai',
    'NO_SHOW' => 'Tidak hadir',
    'CANCELLED' => 'Dibatalkan',
    _ => status,
  };

  Future<void> _openSchedulePickup(Reservation reservation) async {
    final viewerId = _viewer?.id;
    final terms = reservation.acceptedSnapshot ?? reservation.terms;
    final deadline = DateTime.tryParse(terms.resourceDeadline ?? '');
    if (viewerId != reservation.provider.id ||
        reservation.status != ReservationStatus.accepted ||
        reservation.pickup != null ||
        deadline == null) {
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => SchedulePickupPage(
          onNavigate: widget.onNavigate,
          onAccountItemSelected: widget.onNavigate,
          pickupService: PickupService(_service.client),
          reservationService: _service,
          reservationId: reservation.id,
          currentUserId: viewerId!,
          providerId: reservation.provider.id,
          receiverId: reservation.receiver.id,
          reservationStatus: reservation.status,
          pickupExists: reservation.pickup != null,
          contactsReady:
              _viewer?.whatsappNumber?.trim().isNotEmpty == true &&
              reservation.contact?.whatsappNumber?.trim().isNotEmpty == true,
          resourceDeadline: deadline,
          location: terms.location ?? const <String, dynamic>{},
          terms: terms,
          providerName: reservation.provider.displayName,
          receiverName: reservation.receiver.displayName,
          receiverWhatsappUrl: reservation.contact?.whatsappUrl,
        ),
      ),
    );
    if (mounted) await _load();
  }

  Widget _acceptedActions(
    BuildContext context,
    Reservation reservation, {
    required bool isReceiver,
    required bool canCancel,
    required String whatsappReadiness,
  }) {
    final theme = Theme.of(context);
    final terms = reservation.acceptedSnapshot ?? reservation.terms;
    final quantity = '${formatDecimal(terms.quantity)} ${terms.unit ?? ''}'
        .trim();
    final otherParty = isReceiver ? 'provider' : 'receiver';
    final number = reservation.contact?.whatsappNumber;
    final pickupStatus = reservation.pickup == null
        ? 'Belum dijadwalkan'
        : _pickupStatusLabel(reservation.pickup!.status);
    final isProvider = !isReceiver && _viewer?.id == reservation.provider.id;
    final deadline = DateTime.tryParse(terms.resourceDeadline ?? '');

    return _sectionCard(
      context: context,
      title: '$quantity sudah dialokasikan',
      children: [
        _detailRow('Status pickup', pickupStatus),
        if (reservation.pickup?.scheduledAt != null)
          _detailRow(
            'Jadwal pickup',
            formatDateTime(reservation.pickup!.scheduledAt),
          ),
        if (isProvider && reservation.pickup == null && deadline != null) ...[
          const SizedBox(height: AppSpacing.medium),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => _openSchedulePickup(reservation),
              child: const Text('Atur jadwal pickup'),
            ),
          ),
        ],
        Text(
          'Hubungi ${isReceiver ? reservation.provider.displayName : reservation.receiver.displayName} untuk menentukan waktu. Provider akan mencatat jadwalnya.',
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        if (number case final contactNumber? when contactNumber.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.medium),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () =>
                  _openCounterpartyWhatsApp(reservation, contactNumber),
              child: Text('Hubungi $otherParty'),
            ),
          ),
          const SizedBox(height: AppSpacing.medium),
          Row(
            children: [
              Expanded(
                child: _detailRow('WhatsApp $otherParty', contactNumber),
              ),
              IconButton(
                tooltip: 'Salin nomor WhatsApp',
                onPressed: () => _copyWhatsAppNumber(contactNumber),
                icon: const Icon(Icons.copy),
              ),
            ],
          ),
        ] else ...[
          const SizedBox(height: AppSpacing.medium),
          Text(
            'Kontak belum tersedia.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        _detailRow('WhatsApp kamu', whatsappReadiness),
        if (whatsappReadiness == 'Nomor belum diisi')
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.medium),
            child: Text(
              'Isi nomor WhatsApp di profil agar kontak reservasi siap.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        const SizedBox(height: AppSpacing.small),
        Text(
          'Jumlah dan detail kesepakatan sudah terkunci.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        if (canCancel) ...[
          const SizedBox(height: AppSpacing.small),
          Center(
            child: TextButton(
              onPressed: _busyAction == null ? _cancel : null,
              child: const Text('Batalkan reservasi'),
            ),
          ),
        ],
        if (_actionError != null) ...[
          const SizedBox(height: AppSpacing.medium),
          Text(_actionError!, style: TextStyle(color: theme.colorScheme.error)),
        ],
        if (reservation.acceptedAt != null) ...[
          const SizedBox(height: AppSpacing.small),
          Text(
            'Diterima ${formatDateTime(reservation.acceptedAt)}.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
      padding: const EdgeInsets.all(AppSpacing.extraLarge),
    );
  }
}
