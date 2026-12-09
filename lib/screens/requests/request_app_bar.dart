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

AppBar requestAppBar(BuildContext context) => AppBar(
  automaticallyImplyLeading: false,
  centerTitle: false,
  title: Text(
    'food rescue',
    style: TextStyle(color: Theme.of(context).colorScheme.primary),
  ),
);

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
