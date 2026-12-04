import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_rescue_mobile/main.dart';
import 'package:food_rescue_mobile/theme/app_theme.dart';
import 'package:food_rescue_mobile/widgets/status_badge.dart';

void main() {
  testWidgets('app applies the shared theme and keeps four-tab navigation', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(375, 667);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const FoodRescueApp());
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.theme, same(AppTheme.light));
    expect(find.text('Supply Listing'), findsOneWidget);

    await tester.tap(find.text('Request'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      1,
    );
    expect(find.text('Supply Listing'), findsNothing);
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
