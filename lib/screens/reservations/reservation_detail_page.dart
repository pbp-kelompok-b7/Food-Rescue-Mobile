// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../api/api_client.dart';
import '../../api/api_exception.dart';
import '../../models/reservation.dart';
import '../../models/user_ref.dart';
import '../../services/reservation_service.dart';
import '../../theme/app_spacing.dart';
import 'edit_reservation_page.dart';
import 'reservation_widgets.dart';

class ReservationDetailPage extends StatefulWidget {
  const ReservationDetailPage({super.key, required this.id, this.service});

  final int id;
  final ReservationService? service;

  @override
  State<ReservationDetailPage> createState() => _ReservationDetailPageState();
}

class _ReservationDetailPageState extends State<ReservationDetailPage> {
  late final ReservationService _service =
      widget.service ?? ReservationService(ApiClient());

  Reservation? _reservation;
  UserRef? _viewer;
  Object? _loadError;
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
      _viewerError = null;
      _actionError = null;
    });
    try {
      final reservation = await _service.detail(widget.id);
      if (!mounted) return;
      setState(() => _reservation = reservation);
      try {
        final viewer = await _service.currentViewer();
        if (mounted) setState(() => _viewer = viewer);
      } on ApiException catch (error) {
        if (mounted) setState(() => _viewerError = error.displayMessage);
      } on FormatException catch (error) {
        if (mounted) setState(() => _viewerError = error.message);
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
        padding: const EdgeInsets.all(AppSpacing.large),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: theme.textTheme.titleLarge),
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
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.extraSmall),
          Text(value),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reservation = _reservation;

    return Scaffold(
      appBar: AppBar(title: const Text('Detail reservasi')),
      body: SafeArea(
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
    final canCancel =
        isParticipant &&
        (isPending ||
            (reservation.status == ReservationStatus.accepted &&
                pickup?.status != 'COMPLETED'));

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.pageInset),
        children: [
          Text(
            '${reservationReference(reservation.id)} · '
            '${reservationSourceLabel(reservation.sourceType)}',
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.small),
          Text(
            terms.title?.isNotEmpty == true ? terms.title! : 'Detail reservasi',
            style: theme.textTheme.headlineMedium,
          ),
          const SizedBox(height: AppSpacing.medium),
          Align(
            alignment: Alignment.centerLeft,
            child: reservationStatusBadge(reservation.status),
          ),
          const SizedBox(height: AppSpacing.large),
          _sectionCard(
            context: context,
            title: 'Ringkasan kesepakatan',
            children: [
              _detailRow('Provider', reservation.provider.displayName),
              _detailRow('Receiver', reservation.receiver.displayName),
              _detailRow(
                'Jumlah',
                '${formatDecimal(terms.quantity)} ${terms.unit ?? ''}',
              ),
              _detailRow(
                'Cara berbagi',
                terms.mode == 'SELL'
                    ? 'Jual · ${formatPrice(terms.unitPrice)} / ${terms.unit}'
                    : 'Donasi',
              ),
              if (terms.totalPrice != null && terms.mode == 'SELL')
                _detailRow('Total harga', formatPrice(terms.totalPrice)),
              _detailRow(
                'Batas resource',
                terms.resourceDeadline == null
                    ? null
                    : formatDateTime(
                        DateTime.tryParse(terms.resourceDeadline!),
                      ),
              ),
              _detailRow(
                'Lokasi',
                location == null
                    ? null
                    : [
                            location['label']?.toString(),
                            location['area']?.toString(),
                          ]
                          .whereType<String>()
                          .where((value) => value.isNotEmpty)
                          .join(' · '),
              ),
              _detailRow('Kondisi', terms.condition),
              _detailRow('Deskripsi', terms.description),
              _detailRow('Catatan penyimpanan', terms.storageNotes),
              _detailRow('Informasi alergen', terms.allergenNotes),
              _detailRow('Kemasan', terms.packagingStatus),
              _detailRow('Versi pengajuan', 'v${reservation.version}'),
              _detailRow('Dibuat', formatDateTime(reservation.createdAt)),
              if (reservation.acceptedAt != null)
                _detailRow('Diterima', formatDateTime(reservation.acceptedAt)),
              if (reservation.reason != null)
                _detailRow('Alasan', reservation.reason),
            ],
          ),
          if (pickup != null) ...[
            const SizedBox(height: AppSpacing.large),
            _sectionCard(
              context: context,
              title: 'Status pickup',
              children: [
                _detailRow('Status', pickup.status),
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
          if (reservation.status == ReservationStatus.accepted) ...[
            const SizedBox(height: AppSpacing.large),
            _sectionCard(
              context: context,
              title: 'Kontak rekan transaksi',
              children: [
                if (reservation.contact?.whatsappNumber case final number?)
                  Row(
                    children: [
                      Expanded(child: SelectableText(number)),
                      IconButton(
                        tooltip: 'Salin nomor WhatsApp',
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: number));
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Nomor disalin.')),
                            );
                          }
                        },
                        icon: const Icon(Icons.copy),
                      ),
                    ],
                  )
                else
                  const Text(
                    'Nomor WhatsApp belum tersedia. Kontak dibuka setelah reservasi diterima dan nomor rekan transaksi diisi.',
                  ),
              ],
            ),
          ],
          if (viewerId == null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.large),
              child: Text(
                _viewerError ??
                    'Masuk ke akun untuk melihat tindakan yang tersedia.',
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
          if (_actionError != null) ...[
            const SizedBox(height: AppSpacing.large),
            Text(
              _actionError!,
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ],
          if (_loadError != null) ...[
            const SizedBox(height: AppSpacing.large),
            Text(
              describeError(_loadError!),
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ],
          if (_loading) const LinearProgressIndicator(),
          if (viewerId != null && (isPending || canCancel)) ...[
            const SizedBox(height: AppSpacing.large),
            _sectionCard(
              context: context,
              title: 'Tindakan',
              children: [
                if (isPending && isApprover) ...[
                  FilledButton.icon(
                    onPressed: _busyAction == null ? _accept : null,
                    icon: _busyAction == 'accept'
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.check),
                    label: const Text('Terima pengajuan'),
                  ),
                  const SizedBox(height: AppSpacing.small),
                  OutlinedButton.icon(
                    onPressed: _busyAction == null ? _reject : null,
                    icon: const Icon(Icons.close),
                    label: const Text('Tolak pengajuan'),
                  ),
                ],
                if (isPending && isSubmitter) ...[
                  FilledButton.tonal(
                    onPressed: () => _revise(reservation),
                    child: const Text('Ubah jumlah'),
                  ),
                ],
                if (canCancel) ...[
                  const SizedBox(height: AppSpacing.small),
                  TextButton(
                    onPressed: _busyAction == null ? _cancel : null,
                    child: const Text('Batalkan reservasi'),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}
