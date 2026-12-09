import 'package:flutter/material.dart';

import '../../theme/app_spacing.dart';
import 'request_display.dart';

Future<DateTime?> pickRequestDeadline(
  BuildContext context,
  DateTime? deadline,
) async {
  final now = DateTime.now().toUtc().add(requestWibOffset);
  final suggested = deadline?.toUtc().add(requestWibOffset);
  final initial = suggested == null || !suggested.isAfter(now)
      ? now.add(const Duration(hours: 1))
      : suggested;
  final date = await showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: DateTime(now.year, now.month, now.day),
    lastDate: DateTime(9999, 12, 31),
  );
  if (!context.mounted || date == null) return null;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(initial),
    helpText: 'Pilih jam (WIB)',
  );
  if (time == null) return null;
  return DateTime.utc(
    date.year,
    date.month,
    date.day,
    time.hour,
    time.minute,
  ).subtract(requestWibOffset);
}

class RequestFormHeading extends StatelessWidget {
  const RequestFormHeading({
    super.key,
    required this.caption,
    required this.title,
    required this.description,
  });

  final String caption;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          caption,
          style: theme.textTheme.bodySmall?.copyWith(color: colors.primary),
        ),
        const SizedBox(height: AppSpacing.extraLarge),
        Text(title, style: theme.textTheme.headlineMedium),
        Text(
          description,
          style: theme.textTheme.bodyLarge?.copyWith(
            fontSize: 15,
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class RequestLabeledField extends StatelessWidget {
  const RequestLabeledField({
    super.key,
    required this.label,
    required this.child,
  });

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(label, style: Theme.of(context).textTheme.labelLarge),
      const SizedBox(height: AppSpacing.large),
      child,
    ],
  );
}

class RequestFormPicker extends StatelessWidget {
  const RequestFormPicker({
    super.key,
    required this.label,
    required this.placeholder,
    required this.onPressed,
    this.value,
    this.error,
    this.selection,
  });

  final String label;
  final String placeholder;
  final VoidCallback? onPressed;
  final String? value;
  final String? error;
  final String? selection;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return RequestLabeledField(
      label: label,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            label: label,
            child: OutlinedButton(
              onPressed: onPressed,
              style: requestSecondaryButton(colors).copyWith(
                alignment: Alignment.centerLeft,
                padding: const WidgetStatePropertyAll(
                  EdgeInsets.symmetric(horizontal: AppSpacing.medium),
                ),
              ),
              child: Text(
                value ?? placeholder,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          ),
          if (selection != null) ...[
            const SizedBox(height: AppSpacing.small),
            ColoredBox(
              color: requestSelectionColor,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.medium),
                child: Text(
                  '✓ $selection',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.primary,
                  ),
                ),
              ),
            ),
          ],
          if (error != null)
            Text(error!, style: TextStyle(color: colors.error)),
        ],
      ),
    );
  }
}
