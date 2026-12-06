import 'package:material_ui/material_ui.dart';

import '../../api/api_exception.dart';
import '../../models/reservation.dart';

/// Converts an error into a user-facing message.
String describeError(Object error) {
  if (error is ApiException) {
    return error.displayMessage;
  }
  return 'Terjadi kesalahan: $error';
}

void showErrorSnackBar(BuildContext context, Object error) {
  final message = describeError(error);
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

Color _statusColor(ColorScheme scheme, ReservationStatus status) {
  switch (status) {
    case ReservationStatus.pending:
      return Colors.orange.shade700;
    case ReservationStatus.accepted:
      return Colors.green.shade700;
    case ReservationStatus.rejected:
      return scheme.error;
    case ReservationStatus.cancelled:
    case ReservationStatus.unknown:
      return scheme.outline;
  }
}

class ReservationStatusChip extends StatelessWidget {
  const ReservationStatusChip({super.key, required this.status});

  final ReservationStatus status;

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(Theme.of(context).colorScheme, status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color),
      ),
      child: Text(
        reservationStatusLabel(status),
        style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 12),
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
  });

  final IconData icon;
  final String message;
  final VoidCallback? onRetry;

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
              OutlinedButton(onPressed: onRetry, child: const Text('Coba lagi')),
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
  final whole = number.round().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) buffer.write('.');
    buffer.write(whole[i]);
  }
  return 'Rp$buffer';
}
