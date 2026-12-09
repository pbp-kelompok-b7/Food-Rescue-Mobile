import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';

class MobileAppHeader extends StatelessWidget implements PreferredSizeWidget {
  const MobileAppHeader({
    super.key,
    required this.onHome,
    required this.onMenu,
    this.menuOpen = false,
    this.onAccount,
    this.accountOpen = false,
  });

  final VoidCallback onHome;
  final VoidCallback onMenu;
  final bool menuOpen;
  final VoidCallback? onAccount;
  final bool accountOpen;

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
        if (onAccount != null)
          IconButton(
            isSelected: accountOpen,
            tooltip: accountOpen ? 'Tutup menu akun' : 'Akun saya',
            color: colors.primary,
            onPressed: onAccount,
            icon: const Icon(Icons.account_circle_outlined),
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
          selectedIcon: const Icon(Icons.close),
        ),
      ],
    );
  }
}
