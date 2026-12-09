import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_rescue_mobile/main.dart';
import 'package:food_rescue_mobile/theme/app_theme.dart';
import 'package:food_rescue_mobile/widgets/status_badge.dart';

void main() {
  testWidgets('app applies the shared theme and opens modules from the menu', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(375, 667);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const FoodRescueApp());
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.theme, same(AppTheme.light));
    expect(
      find.text('Makanan berlebih? Bagikan, jangan buang.'),
      findsOneWidget,
    );
    expect(find.byType(NavigationBar), findsNothing);

    await tester.tap(find.byTooltip('Buka navigasi'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Papan request'));
    await tester.pumpAndSettle();
    expect(find.text('Request Board'), findsOneWidget);
    expect(find.byTooltip('Tutup navigasi'), findsNothing);

    await tester.tap(find.byTooltip('Buka navigasi'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Cari resource'));
    await tester.pumpAndSettle();
    expect(find.text('Supply Listing'), findsOneWidget);
    expect(find.text('Request Board'), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Supply Listing'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('footer returns to the how-it-works section from a module', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const FoodRescueApp());
    await tester.tap(find.widgetWithText(FilledButton, 'Cari resource'));
    await tester.pumpAndSettle();

    final footerLink = find.text('Cara kerja');
    await tester.scrollUntilVisible(footerLink, 250);
    await tester.pumpAndSettle();
    await tester.tap(footerLink);
    await tester.pumpAndSettle();

    final heading = find.text('Ketemu, sepakat, ambil.');
    expect(heading.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('each badge tone keeps its status label visible', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Column(
            children: [
              for (final tone in StatusBadgeTone.values)
                StatusBadge(label: tone.name, tone: tone),
            ],
          ),
        ),
      ),
    );

    for (final tone in StatusBadgeTone.values) {
      expect(find.text(tone.name), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });
}
