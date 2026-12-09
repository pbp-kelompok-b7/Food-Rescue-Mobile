import 'package:cookie_jar/cookie_jar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_rescue_mobile/data/food_rescue_api.dart';
import 'package:food_rescue_mobile/main.dart';
import 'package:food_rescue_mobile/screens/account_page.dart';
import 'package:food_rescue_mobile/theme/app_theme.dart';
import 'package:food_rescue_mobile/widgets/status_badge.dart';

void main() {
  testWidgets('account validates email and password at mobile width', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 760);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: AccountPage(api: _PreviewApi()),
      ),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.pumpAndSettle();
    expect(find.text('Masukkan email yang valid.'), findsOneWidget);
    expect(find.text('Wajib diisi.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('app applies the shared theme and keeps four-tab navigation', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(375, 667);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(FoodRescueApp(api: _PreviewApi()));
    await tester.pumpAndSettle();
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.theme, same(AppTheme.light));
    expect(
      find.text('Makanan berlebih? Bagikan, jangan buang.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Cari resource'));
    await tester.pumpAndSettle();
    expect(find.text('Surplus ketemu manfaat.'), findsOneWidget);

    await tester.tap(find.text('Request'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      1,
    );
    expect(find.text('Surplus ketemu manfaat.'), findsNothing);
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

class _PreviewApi extends FoodRescueApi {
  _PreviewApi() : super('http://127.0.0.1/api/v1/', CookieJar());

  @override
  Future<Json?> session() async => null;

  @override
  Future<Json> listings(Json filters) async => {'results': <Json>[]};
}
