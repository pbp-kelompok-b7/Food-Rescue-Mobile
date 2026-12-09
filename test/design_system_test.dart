import 'package:cookie_jar/cookie_jar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_rescue_mobile/api/api_client.dart';
import 'package:food_rescue_mobile/data/food_rescue_api.dart';
import 'package:food_rescue_mobile/main.dart';
import 'package:food_rescue_mobile/screens/account_page.dart';
import 'package:food_rescue_mobile/screens/home_page.dart';
import 'package:food_rescue_mobile/screens/supply_listing_page.dart';
import 'package:food_rescue_mobile/services/request_service.dart';
import 'package:food_rescue_mobile/theme/app_theme.dart';
import 'package:food_rescue_mobile/widgets/mobile_app_footer.dart';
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

  testWidgets('the shared menu opens Request Board and Supply Listing', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(375, 667);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: HomePage(
          api: _PreviewApi(),
          requestService: RequestService(_PreviewRequestClient()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Makanan berlebih? Bagikan, jangan buang.'),
      findsOneWidget,
    );
    expect(find.byType(NavigationBar), findsNothing);

    await tester.tap(find.byTooltip('Buka navigasi'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'Reservasi'), findsNothing);
    expect(find.widgetWithText(ListTile, 'Pickup'), findsNothing);
    expect(find.text('Aktivitas'), findsNothing);
    await tester.tap(find.widgetWithText(ListTile, 'Papan request'));
    await tester.pumpAndSettle();
    expect(find.text('Yang kamu punya, mereka butuhkan.'), findsOneWidget);
    expect(find.byTooltip('Tutup navigasi'), findsNothing);

    await tester.tap(find.byTooltip('Buka navigasi'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Cari resource'));
    await tester.pumpAndSettle();
    expect(find.text('Surplus ketemu manfaat.'), findsOneWidget);
    expect(find.text('Yang kamu punya, mereka butuhkan.'), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Surplus ketemu manfaat.'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final width in [390.0, 1280.0]) {
    testWidgets(
      'Request saya shares the module layout at ${width.toInt()} px',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 1200);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final requestClient = _PreviewRequestClient();
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: HomePage(
              api: _PreviewApi(user: {'id': 7, 'display_name': 'Pengguna'}),
              requestService: RequestService(requestClient),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Cari resource'));
        await tester.pumpAndSettle();
        final supplySearch = tester.getRect(find.byType(TextField));

        await tester.tap(find.byTooltip('Akun saya'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ListTile, 'Request saya'));
        await tester.pumpAndSettle();

        expect(find.text('Request saya'), findsOneWidget);
        expect(requestClient.scopes, contains('mine'));
        expect(find.byTooltip('Akun saya'), findsOneWidget);
        expect(find.byType(MobileAppFooter), findsOneWidget);
        final requestSearch = tester.getRect(find.byType(TextFormField));
        expect(requestSearch.left, supplySearch.left);
        expect(requestSearch.width, supplySearch.width);

        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('Yang kamu punya, mereka butuhkan.'), findsOneWidget);
        expect(
          find.text('Masuk untuk membuat request atau menawarkan resource.'),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('footer returns to the how-it-works section from a module', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(FoodRescueApp(api: _PreviewApi()));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Cari resource'));
    await tester.pumpAndSettle();

    final footerLink = find.text('Cara kerja');
    final supplyScroll = find
        .descendant(
          of: find.byType(SupplyListingPage),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(footerLink, 250, scrollable: supplyScroll);
    await tester.pumpAndSettle();
    await tester.tap(footerLink);
    await tester.pumpAndSettle();

    final heading = find.text('Ketemu, sepakat, ambil.');
    expect(heading.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the guest landing banner opens registration', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(FoodRescueApp(api: _PreviewApi()));
    await tester.pumpAndSettle();
    final register = find.widgetWithText(FilledButton, 'Daftar gratis');
    await tester.ensureVisible(register);
    await tester.pumpAndSettle();
    await tester.tap(register);
    await tester.pumpAndSettle();

    expect(find.text('Buat akun'), findsOneWidget);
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
  _PreviewApi({this.user}) : super('http://127.0.0.1/api/v1/', CookieJar());

  final Json? user;

  @override
  Future<Json?> session() async => user;

  @override
  Future<Json> listings(Json filters) async => {'results': <Json>[]};
}

class _PreviewRequestClient extends ApiClient {
  final scopes = <String?>[];

  @override
  Future<dynamic> get(String path, {Json? query}) async {
    if (path != '/requests/') throw StateError('Unexpected test path: $path');
    scopes.add(query?['scope'] as String?);
    return {'count': 0, 'results': <Json>[]};
  }
}
