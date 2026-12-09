import 'package:flutter/material.dart';

import '../../theme/app_spacing.dart';

class PickupModuleHeader extends StatelessWidget implements PreferredSizeWidget {
  const PickupModuleHeader({
    super.key,
    required this.onHome,
    required this.onMenu,
    required this.menuOpen,
    this.onAccount,
    this.onAccountItemSelected,
  });

  final VoidCallback onHome;
  final VoidCallback onMenu;
  final bool menuOpen;
  final VoidCallback? onAccount;
  final ValueChanged<String>? onAccountItemSelected;

  @override
  Size get preferredSize => const Size.fromHeight(68);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return AppBar(
      automaticallyImplyLeading: false,
      toolbarHeight: preferredSize.height,
      titleSpacing: AppSpacing.pageInset,
      elevation: 0,
      scrolledUnderElevation: 0,
      shape: Border(bottom: BorderSide(color: colors.outlineVariant)),
      title: InkWell(
        onTap: onHome,
        child: SizedBox(
          height: 48,
          child: Align(
            alignment: Alignment.centerLeft,
            widthFactor: 1,
            child: Semantics(
              label: 'Beranda Food Rescue',
              button: true,
              excludeSemantics: true,
              child: Text(
                'food rescue',
                style: theme.textTheme.titleLarge?.copyWith(
                  color: colors.primary,
                ),
              ),
            ),
          ),
        ),
      ),
      actionsPadding: const EdgeInsets.only(right: 18),
      actions: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: colors.primaryContainer,
            shape: BoxShape.circle,
          ),
          child: PopupMenuButton<String>(
            tooltip: 'Akun saya',
            position: PopupMenuPosition.under,
            offset: const Offset(0, 8),
            padding: EdgeInsets.zero,
            elevation: 4,
            color: colors.surface,
            constraints: const BoxConstraints(minWidth: 220, maxWidth: 240),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.control),
              side: BorderSide(color: colors.outlineVariant),
            ),
            icon: Icon(Icons.account_circle_outlined, color: colors.primary),
            onSelected: (item) {
              if (onAccountItemSelected != null) {
                onAccountItemSelected!(item);
              } else if (item == 'Profil saya') {
                onAccount?.call();
              }
            },
            itemBuilder: (context) => [
              for (final item in const [
                'Profil saya',
                'Supply saya',
                'Request saya',
                'Reservasi',
                'Pickup',
                'Keluar',
              ])
                PopupMenuItem<String>(
                  value: item,
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.medium),
                  child: Text(
                    item,
                    style: item == 'Keluar'
                        ? theme.textTheme.labelLarge?.copyWith(color: colors.primary)
                        : theme.textTheme.labelLarge?.copyWith(color: colors.onSurface),
                  ),
                ),
            ],
          ),
        ),
        IconButton(
          isSelected: menuOpen,
          tooltip: menuOpen ? 'Tutup navigasi' : 'Buka navigasi',
          onPressed: onMenu,
          icon: SizedBox.square(
            dimension: 24,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var line = 0; line < 3; line++)
                  Container(
                    width: 18,
                    height: 2,
                    margin: const EdgeInsets.symmetric(vertical: 2.5),
                    decoration: BoxDecoration(
                      color: colors.onSurface,
                      borderRadius: BorderRadius.circular(1),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class PickupNavigationMenu extends StatelessWidget {
  const PickupNavigationMenu({
    super.key,
    required this.destinations,
    required this.onSelected,
  });

  final List<String> destinations;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: colors.surface,
      shape: Border(bottom: BorderSide(color: colors.outlineVariant)),
      child: ListView(
        primary: false,
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.pageInset,
          AppSpacing.medium,
          AppSpacing.pageInset,
          AppSpacing.extraLarge,
        ),
        children: [
          for (final destination in destinations)
            ListTile(
              title: Text(destination),
              titleTextStyle: theme.textTheme.labelLarge,
              minTileHeight: 48,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              onTap: () => onSelected(destination),
            ),
        ],
      ),
    );
  }
}
