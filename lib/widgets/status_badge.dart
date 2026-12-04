import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';

enum StatusBadgeTone { neutral, success, info, warning, danger }

/// A visible status label. Each module decides what its statuses mean.
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    this.tone = StatusBadgeTone.neutral,
  });

  final String label;
  final StatusBadgeTone tone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final (background, foreground) = switch (tone) {
      StatusBadgeTone.neutral => (
        colors.secondaryContainer,
        colors.onSecondaryContainer,
      ),
      StatusBadgeTone.success => (
        colors.primaryContainer,
        colors.onPrimaryContainer,
      ),
      StatusBadgeTone.info => (
        colors.surfaceContainerHighest,
        colors.onSurface,
      ),
      StatusBadgeTone.warning => (
        colors.tertiaryContainer,
        colors.onTertiaryContainer,
      ),
      StatusBadgeTone.danger => (
        colors.errorContainer,
        colors.onErrorContainer,
      ),
    };

    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.control),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.small,
          vertical: AppSpacing.extraSmall,
        ),
        child: Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(color: foreground),
        ),
      ),
    );
  }
}
