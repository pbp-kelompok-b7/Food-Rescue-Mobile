import 'package:flutter/material.dart';

import '../../theme/app_spacing.dart';
import 'request_display.dart';

const requestDetailPadding = EdgeInsets.fromLTRB(
  AppSpacing.large,
  AppSpacing.medium,
  AppSpacing.large,
  40,
);

const requestFormPadding = EdgeInsets.fromLTRB(
  AppSpacing.pageInset,
  AppSpacing.medium,
  AppSpacing.pageInset,
  40,
);

typedef RequestPageChrome = ({
  PreferredSizeWidget Function(BuildContext) appBar,
  WidgetBuilder footer,
});

AppBar requestAppBar(
  BuildContext context, {
  VoidCallback? onHome,
  VoidCallback? onProfile,
  List<(String, VoidCallback)> navigation = const [],
}) {
  final colors = Theme.of(context).colorScheme;
  final wordmark = Text('food rescue', style: TextStyle(color: colors.primary));
  return AppBar(
    automaticallyImplyLeading: false,
    centerTitle: false,
    title: onHome == null
        ? wordmark
        : InkWell(
            onTap: onHome,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.small),
              child: wordmark,
            ),
          ),
    actionsPadding: const EdgeInsets.only(right: AppSpacing.large),
    actions: [
      if (onProfile != null)
        IconButton(
          tooltip: 'Profil dan kontak',
          color: colors.primary,
          onPressed: onProfile,
          icon: const Icon(Icons.account_circle_outlined),
        ),
      if (navigation.isNotEmpty)
        PopupMenuButton<VoidCallback>(
          tooltip: 'Buka navigasi',
          icon: const Icon(Icons.menu),
          onSelected: (open) => open(),
          itemBuilder: (_) => [
            for (final (label, action) in navigation)
              PopupMenuItem(value: action, child: Text(label)),
          ],
        ),
    ],
  );
}

class RequestPageBody extends StatelessWidget {
  const RequestPageBody({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: requestPageWidth),
        child: child,
      ),
    ),
  );
}

class RequestBackButton extends StatelessWidget {
  const RequestBackButton({super.key});

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: TextButton(
      onPressed: () => Navigator.of(context).maybePop(),
      child: const Text('← Kembali'),
    ),
  );
}
