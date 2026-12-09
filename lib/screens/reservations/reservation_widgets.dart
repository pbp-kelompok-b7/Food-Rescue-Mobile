// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../api/api_exception.dart';
import '../../models/reservation.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/status_badge.dart';

/// Converts an error into a user-facing message.
String describeError(Object error) {
  if (error is ApiException) {
    return error.displayMessage;
  }
  if (error is FormatException) return error.message;
  return 'Terjadi kesalahan: $error';
}

void showErrorSnackBar(BuildContext context, Object error) {
  final message = describeError(error);
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

StatusBadge reservationStatusBadge(ReservationStatus status) {
  final (label, tone) = switch (status) {
    ReservationStatus.pending => (
      reservationStatusLabel(status),
      StatusBadgeTone.warning,
    ),
    ReservationStatus.accepted => (
      reservationStatusLabel(status),
      StatusBadgeTone.success,
    ),
    ReservationStatus.rejected => (
      reservationStatusLabel(status),
      StatusBadgeTone.danger,
    ),
    ReservationStatus.cancelled => (
      reservationStatusLabel(status),
      StatusBadgeTone.neutral,
    ),
    ReservationStatus.unknown => (
      reservationStatusLabel(status),
      StatusBadgeTone.neutral,
    ),
  };
  return StatusBadge(label: label, tone: tone);
}

String reservationReference(int id) => 'RSV-${id.toString().padLeft(3, '0')}';

String reservationSourceLabel(SourceType sourceType) {
  switch (sourceType) {
    case SourceType.listingClaim:
      return 'Claim listing';
    case SourceType.requestOffer:
      return 'Penawaran request';
    case SourceType.unknown:
      return 'Reservasi';
  }
}

bool reservationViewerIsApprover(Reservation reservation, int? viewerId) {
  if (viewerId == null) return false;
  final approverId = switch (reservation.sourceType) {
    SourceType.listingClaim => reservation.provider.id,
    SourceType.requestOffer => reservation.receiver.id,
    SourceType.unknown => null,
  };
  if (approverId == null) return false;
  return viewerId == approverId;
}

String reservationFollowUp(Reservation reservation, int? viewerId) {
  final isProvider = viewerId == reservation.provider.id;
  final other = isProvider
      ? reservation.receiver.displayName
      : reservation.provider.displayName;
  switch (reservation.status) {
    case ReservationStatus.pending:
      return reservationViewerIsApprover(reservation, viewerId)
          ? '$other mengajukan ${formatDecimal(reservation.terms.quantity)} ${reservation.terms.unit ?? ''}'
          : 'Menunggu keputusan ${reservation.sourceType == SourceType.listingClaim ? reservation.provider.displayName : reservation.receiver.displayName}';
    case ReservationStatus.accepted:
      return reservation.pickup == null
          ? 'Koordinasikan waktu pickup dengan $other'
          : 'Pickup ${reservation.pickup!.status.toLowerCase()}';
    case ReservationStatus.rejected:
      return 'Pengajuan ditolak';
    case ReservationStatus.cancelled:
      return 'Reservasi dibatalkan';
    case ReservationStatus.unknown:
      return 'Lihat detail reservasi';
  }
}

class ReservationCard extends StatelessWidget {
  const ReservationCard({
    super.key,
    required this.reservation,
    required this.viewerId,
    required this.onTap,
  });

  final Reservation reservation;
  final int? viewerId;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final terms = reservation.acceptedSnapshot ?? reservation.terms;
    final quantity = formatDecimal(terms.quantity);
    final unit = terms.unit ?? '';
    final sharing = terms.mode == 'SELL'
        ? '${formatPrice(terms.unitPrice)} / $unit'
        : 'Donasi';

    return Card(
      margin: EdgeInsets.zero,
      color: theme.colorScheme.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.control),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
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
                      '${reservationReference(reservation.id)} · ${reservationSourceLabel(reservation.sourceType)}',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  reservationStatusBadge(reservation.status),
                ],
              ),
              const SizedBox(height: AppSpacing.medium),
              Text(
                terms.title?.isNotEmpty == true
                    ? terms.title!
                    : reservationSourceLabel(reservation.sourceType),
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.small),
              Text('$quantity $unit · $sharing'),
              const SizedBox(height: AppSpacing.small),
              Text(
                reservationFollowUp(reservation, viewerId),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.small),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: onTap,
                  icon: const Icon(Icons.arrow_forward),
                  label: Text(
                    reservation.status == ReservationStatus.pending &&
                            reservationViewerIsApprover(reservation, viewerId)
                        ? 'Tinjau'
                        : 'Lihat detail',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Centered message with an optional retry button, used for empty and error
/// states.
class MessageView extends StatelessWidget {
  const MessageView({
    super.key,
    required this.icon,
    required this.message,
    this.onRetry,
    this.retryLabel = 'Coba lagi',
  });

  final IconData icon;
  final String message;
  final VoidCallback? onRetry;
  final String retryLabel;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            if (onRetry != null) ...[
              const SizedBox(height: 12),
              OutlinedButton(onPressed: onRetry, child: Text(retryLabel)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Formats a backend decimal string for display, trimming trailing zeros
/// ("2.000" → "2", "2.500" → "2.5").
String formatDecimal(String? value) {
  if (value == null || value.isEmpty) return '-';
  if (!value.contains('.')) return value;
  var trimmed = value.replaceFirst(RegExp(r'0+$'), '');
  if (trimmed.endsWith('.')) trimmed = trimmed.substring(0, trimmed.length - 1);
  return trimmed;
}

/// Formats a price string as Rupiah, or "Gratis" for zero.
String formatPrice(String? value) {
  if (value == null) return '-';
  final number = double.tryParse(value);
  if (number == null) return value;
  if (number == 0) return 'Gratis';
  return NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp',
    decimalDigits: 2,
  ).format(number);
}

String formatDateTime(DateTime? value) {
  if (value == null) return '—';
  final jakarta = value.toUtc().add(const Duration(hours: 7));
  return '${DateFormat('d MMM yyyy, HH.mm', 'id_ID').format(jakarta)} WIB';
}

class ReservationAgreementSummary extends StatelessWidget {
  const ReservationAgreementSummary({
    super.key,
    required this.reference,
    required this.title,
    required this.provider,
    required this.receiver,
    required this.quantityAndMode,
    this.deadline,
    this.location,
    this.condition,
    this.description,
    this.totalPrice,
  });

  final String reference;
  final String title;
  final String provider;
  final String receiver;
  final String quantityAndMode;
  final String? deadline;
  final String? location;
  final String? condition;
  final String? description;
  final String? totalPrice;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      color: colors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.control),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.large),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              reference,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.extraSmall),
            Text(
              title,
              style: theme.textTheme.titleLarge?.copyWith(fontSize: 20),
            ),
            const SizedBox(height: AppSpacing.large),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _participant(context, 'Provider', provider)),
                const SizedBox(width: AppSpacing.large),
                Expanded(child: _participant(context, 'Receiver', receiver)),
              ],
            ),
            const SizedBox(height: AppSpacing.large),
            _summaryValue(context, 'Jumlah & cara berbagi', quantityAndMode),
            if (totalPrice != null && totalPrice!.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.large),
              _summaryValue(context, 'Total harga', totalPrice!),
            ],
            if (deadline != null && deadline!.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.large),
              _summaryValue(context, 'Batas konsumsi', deadline!),
            ],
            if (location != null && location!.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.large),
              _summaryValue(context, 'Lokasi resource', location!),
            ],
            if (condition != null && condition!.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.large),
              _summaryValue(context, 'Kondisi resource', condition!),
            ],
            if (description != null && description!.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.large),
              _summaryValue(context, 'Deskripsi', description!),
            ],
          ],
        ),
      ),
    );
  }

  Widget _participant(BuildContext context, String label, String name) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: AppSpacing.extraSmall),
        Text(name, style: Theme.of(context).textTheme.bodyLarge),
      ],
    );
  }

  Widget _summaryValue(BuildContext context, String label, String value) {
    final theme = Theme.of(context);
    return Column(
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
    );
  }
}
