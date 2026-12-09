import 'package:flutter/material.dart';

import '../../theme/app_spacing.dart';
import 'request_display.dart';

AppBar requestAppBar(
  BuildContext context, {
  required String page,
  double height = kToolbarHeight,
  ValueChanged<int>? navigateFromBoard,
  VoidCallback? onDashboard,
}) {
  final theme = Theme.of(context);
  final colors = theme.colorScheme;
  final navigator = Navigator.of(context);
  final viewportWidth = MediaQuery.sizeOf(context).width;
  final sideGutter = viewportWidth > requestMobileWidth
      ? (viewportWidth - requestMobileWidth) / 2
      : 0.0;
  final Widget menu;
  if (navigateFromBoard == null) {
    menu = PopupMenuButton<VoidCallback>(
      tooltip: 'Menu',
      icon: const Icon(Icons.menu),
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        PopupMenuItem(
          value: () => navigator.maybePop(),
          child: const Text('Kembali'),
        ),
        PopupMenuItem(
          value: () => navigator.popUntil((route) => route.isFirst),
          child: const Text('Papan request'),
        ),
      ],
    );
  } else {
    menu = PopupMenuButton<int>(
      tooltip: 'Menu',
      icon: const Icon(Icons.menu),
      onSelected: (destination) {
        if (destination == 4) {
          onDashboard?.call();
        } else {
          navigateFromBoard(destination);
        }
      },
      itemBuilder: (_) => [
        const PopupMenuItem(value: 0, child: Text('Cari resource')),
        const PopupMenuItem(value: 1, child: Text('Papan request')),
        const PopupMenuItem(value: 2, child: Text('Reservasi')),
        const PopupMenuItem(value: 3, child: Text('Pickup')),
        if (onDashboard != null)
          const PopupMenuItem(value: 4, child: Text('Dashboard')),
      ],
    );
  }
  return AppBar(
    toolbarHeight: height,
    automaticallyImplyLeading: false,
    titleSpacing: AppSpacing.pageInset,
    title: Padding(
      padding: EdgeInsets.only(left: sideGutter),
      child: Text(
        'food rescue',
        semanticsLabel: page,
        style: theme.textTheme.titleLarge?.copyWith(color: colors.primary),
      ),
    ),
    shape: Border(bottom: BorderSide(color: colors.outlineVariant)),
    actions: [
      menu,
      SizedBox(width: sideGutter + AppSpacing.large),
    ],
  );
}
