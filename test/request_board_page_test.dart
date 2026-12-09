import 'dart:async';
import 'dart:math';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_rescue_mobile/api/api_client.dart';
import 'package:food_rescue_mobile/api/api_exception.dart';
import 'package:food_rescue_mobile/data/food_rescue_api.dart';
import 'package:food_rescue_mobile/screens/home_page.dart';
import 'package:food_rescue_mobile/screens/request_board_page.dart';
import 'package:food_rescue_mobile/screens/requests/request_detail_page.dart';
import 'package:food_rescue_mobile/screens/requests/request_filter_sheet.dart';
import 'package:food_rescue_mobile/screens/requests/request_offer_form_page.dart';
import 'package:food_rescue_mobile/screens/supply_listing_page.dart';
import 'package:food_rescue_mobile/services/request_service.dart';
import 'package:food_rescue_mobile/services/reservation_service.dart';
import 'package:food_rescue_mobile/theme/app_theme.dart';

const _request = {
  'id': 10,
  'owner': {'id': 22, 'display_name': 'Receiver'},
  'category': 'coffee_grounds',
  'resource_type': 'COMPOSTABLE_FOOD_WASTE',
  'intended_use': 'COMPOSTING',
  'quantity_needed': '5.000',
  'quantity_remaining': '2.500',
  'unit': 'KG',
  'location': {'area': 'Depok'},
  'valid_until': '2036-12-09T03:00:00Z',
  'status': 'OPEN',
  'donate_only': true,
};

class _RequestApiClient extends ApiClient {
  final calls = <String>[];
  final queries = <Map<String, dynamic>?>[];
  var response = Completer<Map<String, dynamic>>();
  int? viewerId = 31;
  Json? referenceData;

  @override
  Future<dynamic> get(String path, {Map<String, dynamic>? query}) {
    calls.add(path);
    queries.add(query);
    if (path == '/reference-data/' && referenceData != null) {
      return Future.value(referenceData);
    }
    if (path == '/auth/session/') {
      final id = viewerId;
      return Future.value({
        'authenticated': id != null,
        'user': id == null ? null : {'id': id, 'display_name': 'Viewer'},
      });
    }
    return response.future;
  }
}

class _LayoutSupplyApi extends FoodRescueApi {
  _LayoutSupplyApi({this.user}) : super('http://localhost/api/v1', CookieJar());

  final Json? user;

  @override
  Future<Json?> session() async => user;

  @override
  Future<Json> listing(String id) async => {
    'id': 1,
    'title': 'Ampas kopi',
    'description': 'Untuk kompos.',
    'resource_type': 'COMPOSTABLE_FOOD_WASTE',
    'status': 'AVAILABLE',
    'mode': 'DONATE',
    'quantity_available': '2.500',
    'unit': 'kg',
  };
}

Map<String, dynamic> _page({
  List<Map<String, dynamic>> results = const [_request],
  String? next,
  String? previous,
}) => {
  'count': results.length,
  'results': results,
  'next': next,
  'previous': previous,
};

Future<void> _showBoardItem(WidgetTester tester, Finder item) async {
  await tester.scrollUntilVisible(
    item,
    160,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    final view = TestWidgetsFlutterBinding.ensureInitialized()
        .platformDispatcher
        .implicitView!;
    view.physicalSize = const Size(750, 1100);
    view.devicePixelRatio = 1;
    addTearDown(view.resetPhysicalSize);
    addTearDown(view.resetDevicePixelRatio);
  });

  testWidgets('loads the public list and displays a real response shape', (
    tester,
  ) async {
    final client = _RequestApiClient();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: RequestBoardPage(service: RequestService(client))),
      ),
    );

    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(client.calls, ['/requests/']);

    client.response.complete(_page());
    await tester.pumpAndSettle();

    expect(find.text('Kebutuhan Ampas kopi'), findsOneWidget);
    expect(find.text('Bahan organik'), findsOneWidget);
    expect(find.text('Sisa kebutuhan 2,5 kg'), findsOneWidget);
    expect(find.text('Depok'), findsOneWidget);
    expect(find.text('Terima penawaran sampai 9 Des, 10.00'), findsOneWidget);
  });

  for (final width in [390.0, 925.0]) {
    testWidgets('Request and Supply detail align at ${width.toInt()} px', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 1100);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: SupplyDetailPage(
            id: '1',
            api: _LayoutSupplyApi(),
            user: null,
            onLogin: () async => null,
            onClaim: (_) async {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      final supplyWordmark = tester.getTopLeft(find.text('food rescue'));
      final supplyBack = tester.getTopLeft(find.text('← Kembali'));
      final supplyAction = tester.getRect(
        find.widgetWithText(FilledButton, 'Masuk untuk ajukan klaim'),
      );
      final supplyCaption = tester.getTopLeft(find.text('SUPPLY / DETAIL'));

      final client = _RequestApiClient()..viewerId = null;
      client.response.complete(_request);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: RequestDetailPage(
            requestId: 10,
            service: RequestService(client),
            reservationService: ReservationService(client),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('food rescue')), supplyWordmark);
      expect(tester.getTopLeft(find.text('← Kembali')), supplyBack);
      expect(tester.getTopLeft(find.text('REQUEST / DETAIL')), supplyCaption);
      final requestAction = tester.getRect(
        find.widgetWithText(FilledButton, 'Masuk untuk menawarkan'),
      );
      expect(requestAction.left, supplyAction.left);
      expect(requestAction.size, supplyAction.size);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'request metadata and footer actions work through the home routes',
    (tester) async {
      const title = 'Ampas kopi untuk kebun komunitas';
      const description = 'Untuk kompos di kebun warga.';
      final request = {..._request, 'title': title, 'description': description};
      final client = _RequestApiClient()
        ..referenceData = {
          'resource_types': [],
          'categories': [],
          'suitabilities': [],
          'units': [],
        };
      client.response.complete(_page(results: [request]));

      const user = {'id': 31, 'display_name': 'Penawar'};
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: HomePage(
            api: _LayoutSupplyApi(user: user),
            requestService: RequestService(client),
            reservationService: ReservationService(client),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Buka navigasi'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'Papan request'));
      await tester.pumpAndSettle();
      expect(find.text(title), findsOneWidget);

      client.response = Completer<Map<String, dynamic>>()..complete(request);
      await tester.ensureVisible(find.text(title));
      await tester.tap(find.text(title));
      await tester.pumpAndSettle();
      expect(find.text(title), findsOneWidget);
      expect(find.text(description), findsWidgets);
      expect(find.byTooltip('Profil dan kontak'), findsOneWidget);
      expect(find.byTooltip('Buka navigasi'), findsOneWidget);

      final offer = find.widgetWithText(FilledButton, 'Tawarkan resource');
      await tester.ensureVisible(offer);
      await tester.tap(offer);
      await tester.pumpAndSettle();
      expect(find.textContaining(title), findsOneWidget);
      expect(find.byTooltip('Profil dan kontak'), findsOneWidget);

      final footer = find.text('Berbagi & akun');
      await _showBoardItem(tester, footer);
      expect(footer, findsOneWidget);
      final create = find.text('Buat request');
      await tester.ensureVisible(create);
      await tester.pumpAndSettle();
      await tester.tap(create);
      await tester.pumpAndSettle();
      expect(find.text('Lagi butuh apa?'), findsOneWidget);
      expect(find.byTooltip('Buka navigasi'), findsOneWidget);
      expect(find.byTooltip('Profil dan kontak'), findsOneWidget);
    },
  );

  testWidgets('detail and offer use the shared layout in a wide viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 1100);
    final client = _RequestApiClient();
    final reservationService = ReservationService(client);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RequestBoardPage(
            service: RequestService(client),
            reservationService: reservationService,
          ),
        ),
      ),
    );
    client.response.complete(_page());
    await tester.pumpAndSettle();

    client.response = Completer<Map<String, dynamic>>();
    await tester.tap(find.text('Kebutuhan Ampas kopi'));
    await tester.pump();
    expect(client.calls, ['/requests/', '/requests/10/', '/auth/session/']);
    client.response.complete({..._request, 'quantity_remaining': '1.250'});
    await tester.pumpAndSettle();

    expect(find.text('Butuh ampas kopi'), findsOneWidget);
    final wordmark = tester.getRect(find.text('food rescue'));
    expect(wordmark.left, 16);
    expect(find.text('← Kembali'), findsOneWidget);
    expect(wordmark.width, greaterThan(0));
    expect(find.text('Edit Request'), findsNothing);
    expect(find.text('Tutup Request'), findsNothing);
    expect(find.text('Hapus / Arsipkan'), findsNothing);
    expect(find.text('Sisa 1,25 kg dibutuhkan'), findsOneWidget);
    expect(find.text('Donasi saja · Kompos'), findsOneWidget);

    final offer = find.widgetWithText(FilledButton, 'Tawarkan resource');
    final offerRect = tester.getRect(offer);
    expect(offerRect.width, 548);
    expect(offerRect.center.dx, 640);
    expect(
      offerRect.top,
      greaterThan(
        tester.getBottomLeft(find.text('Sisa 1,25 kg dibutuhkan')).dy,
      ),
    );
    await tester.ensureVisible(offer);
    await tester.tap(offer);
    await tester.pumpAndSettle();

    final form = tester.widget<RequestOfferFormPage>(
      find.byType(RequestOfferFormPage),
    );
    expect(form.requestId, 10);
    expect(form.service, same(reservationService));
    expect(client.calls.last, '/requests/10/');
    expect(find.text('ID request'), findsNothing);
    expect(find.text('Resource yang ditawarkan'), findsOneWidget);
    expect(find.text('Jumlah penawaran'), findsOneWidget);
    expect(find.text('Lokasi & ketersediaan'), findsOneWidget);
    final resource = tester.getTopLeft(find.text('Resource yang ditawarkan'));
    final title = tester.getTopLeft(find.text('Nama resource'));
    expect(title.dx, resource.dx);
    expect(title.dy, greaterThan(resource.dy));
    final quantity = tester.getTopLeft(find.text('Jumlah'));
    final unit = tester.getTopLeft(find.text('Satuan'));
    expect(unit.dx, quantity.dx);
    expect(unit.dy, greaterThan(quantity.dy));
    final submit = tester.getRect(
      find.widgetWithText(FilledButton, 'Ajukan penawaran'),
    );
    final cancel = tester.getRect(find.widgetWithText(OutlinedButton, 'Batal'));
    expect(submit.width, 508);
    expect(cancel.left, submit.left);
    expect(cancel.top, greaterThan(submit.bottom));

    final amount = find.widgetWithText(TextField, 'Sisa 1,25 kg');
    await tester.ensureVisible(amount);
    await tester.enterText(amount, '1,2501');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    final send = find.widgetWithText(FilledButton, 'Ajukan penawaran');
    await tester.ensureVisible(send);
    await tester.pumpAndSettle();
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(find.textContaining('maksimal 3 angka desimal'), findsOneWidget);
  });

  testWidgets(
    'shows an unavailable state when the request detail returns 404',
    (tester) async {
      final client = _RequestApiClient();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RequestBoardPage(service: RequestService(client)),
          ),
        ),
      );
      client.response.complete(_page());
      await tester.pumpAndSettle();

      client.response = Completer<Map<String, dynamic>>();
      await tester.tap(find.text('Kebutuhan Ampas kopi'));
      await tester.pump();
      client.response.completeError(
        ApiException(statusCode: 404, message: 'Request not found.'),
      );
      await tester.pumpAndSettle();

      expect(find.text('Permintaan ini sudah tidak tersedia.'), findsOneWidget);
      expect(
        find.widgetWithText(FilledButton, 'Tawarkan resource'),
        findsNothing,
      );
    },
  );

  testWidgets('retries a failed request and handles an empty response', (
    tester,
  ) async {
    final client = _RequestApiClient();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: RequestBoardPage(service: RequestService(client))),
      ),
    );
    client.response.completeError(
      ApiException(statusCode: 503, message: 'Layanan sedang sibuk.'),
    );
    await tester.pumpAndSettle();

    expect(find.text('Layanan sedang sibuk.'), findsOneWidget);

    client.response = Completer<Map<String, dynamic>>();
    await tester.tap(find.text('Coba lagi'));
    await tester.pump();
    expect(client.calls, ['/requests/', '/requests/']);

    client.response.complete(_page(results: []));
    await tester.pumpAndSettle();

    expect(find.text('Belum ada permintaan aktif.'), findsOneWidget);
    expect(find.text('Coba lagi'), findsNothing);
  });

  testWidgets('applies the submitted search on page one', (tester) async {
    final client = _RequestApiClient();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: RequestBoardPage(service: RequestService(client))),
      ),
    );
    client.response.complete(_page(next: '?page=2'));
    await tester.pumpAndSettle();

    client.response = Completer<Map<String, dynamic>>();
    await _showBoardItem(tester, find.byTooltip('Halaman berikutnya'));
    await tester.tap(find.byTooltip('Halaman berikutnya'));
    expect(client.queries.last, {'page': 2});
    client.response.complete(_page(previous: '?page=1'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, ' a ');
    await tester.tap(find.text('Cari request'));
    await tester.pumpAndSettle();
    expect(find.text('Masukkan minimal 2 karakter.'), findsOneWidget);
    expect(client.queries.length, 2);

    client.response = Completer<Map<String, dynamic>>();
    await tester.enterText(find.byType(TextFormField).first, ' ampas ');
    await tester.tap(find.text('Cari request'));
    expect(client.queries.last, {'page': 1, 'q': 'ampas'});
    client.response.complete(_page(results: []));
    await tester.pumpAndSettle();
    expect(find.text('Tidak ada permintaan yang sesuai.'), findsOneWidget);
  });

  testWidgets('keeps area and applied filters when moving to the next page', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 1100);
    final client = _RequestApiClient();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: RequestBoardPage(service: RequestService(client))),
      ),
    );
    client.response.complete(_page());
    await tester.pumpAndSettle();

    client.response = Completer<Map<String, dynamic>>();
    await tester.tap(find.text('Filter'));
    await tester.pump();
    expect(client.calls.last, '/reference-data/');
    client.response.complete({
      'resource_types': [
        {'code': 'COMPOSTABLE_FOOD_WASTE', 'label': 'Sisa pangan organik'},
      ],
      'categories': [
        {
          'code': 'coffee_grounds',
          'label': 'Ampas kopi',
          'resource_type': 'COMPOSTABLE_FOOD_WASTE',
        },
      ],
      'suitabilities': [
        {'code': 'COMPOSTING', 'label': 'Kompos'},
      ],
      'units': [
        {'code': 'kg', 'label': 'Kilogram', 'max_decimal_places': 3},
      ],
    });
    await tester.pumpAndSettle();

    final sheet = tester.getRect(find.byType(RequestFilterSheet));
    expect(sheet.width, 480);
    expect(sheet.center.dx, 640);

    Finder inFilters(String label) => find.descendant(
      of: find.byType(RequestFilterSheet),
      matching: find.text(label),
    );

    await tester.tap(inFilters('Semua jenis'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bahan organik').last);
    await tester.pumpAndSettle();

    await tester.tap(inFilters('Semua preferensi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Donasi saja').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Filter lainnya'));
    await tester.tap(find.text('Filter lainnya'));
    await tester.pumpAndSettle();
    final area = find.widgetWithText(TextField, 'Kota atau area');
    await tester.ensureVisible(area);
    await tester.enterText(area, ' Depok ');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();

    client.response = Completer<Map<String, dynamic>>();
    await tester.ensureVisible(find.text('Terapkan filter'));
    await tester.tap(find.text('Terapkan filter'));
    const filters = {
      'area': 'Depok',
      'resource_type': 'COMPOSTABLE_FOOD_WASTE',
      'donate_only': 'true',
    };
    expect(client.queries.last, {'page': 1, ...filters});
    client.response.complete(_page(next: '?page=2'));
    await tester.pumpAndSettle();
    expect(find.text('Bahan organik'), findsWidgets);
    expect(find.text('Donasi saja'), findsNWidgets(2));

    client.response = Completer<Map<String, dynamic>>();
    await _showBoardItem(tester, find.byTooltip('Halaman berikutnya'));
    await tester.tap(find.byTooltip('Halaman berikutnya'));
    expect(client.queries.last, {'page': 2, ...filters});
    client.response.complete(_page(previous: '?page=1'));
    await tester.pumpAndSettle();

    await _showBoardItem(tester, find.text('Halaman 2'));
    expect(find.text('Halaman 2'), findsOneWidget);
  });

  testWidgets(
    'public detail checks identity and protects the owner from offering',
    (tester) async {
      final client = _RequestApiClient()..viewerId = 22;
      final service = RequestService(client);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RequestBoardPage(
              service: service,
              reservationService: ReservationService(client),
            ),
          ),
        ),
      );
      client.response.complete(_page());
      await tester.pumpAndSettle();

      client.response = Completer<Map<String, dynamic>>();
      await tester.tap(find.text('Kebutuhan Ampas kopi'));
      await tester.pump();
      client.response.complete({
        ..._request,
        'quantity_allocated': '1.000',
        'quantity_fulfilled': '1.500',
      });
      await tester.pumpAndSettle();

      expect(find.text('Tawarkan resource'), findsNothing);
      expect(find.text('Edit Request'), findsOneWidget);
      expect(find.text('Sudah dialokasikan'), findsOneWidget);
      expect(find.text('1 kg'), findsOneWidget);
      expect(find.text('Sudah diterima'), findsOneWidget);
      expect(find.text('1,5 kg'), findsOneWidget);
      final incomingOffers = find.text('Buka Reservasi');
      await _showBoardItem(tester, incomingOffers);
      expect(incomingOffers, findsOneWidget);
    },
  );

  testWidgets('status filter is sent only by Request Saya', (tester) async {
    final client = _RequestApiClient();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RequestBoardPage(service: RequestService(client), mine: true),
        ),
      ),
    );
    client.response.complete(_page());
    await tester.pumpAndSettle();

    client.response = Completer<Map<String, dynamic>>();
    await tester.tap(find.text('Filter'));
    await tester.pump();
    client.response.complete({
      'resource_types': [],
      'categories': [],
      'suitabilities': [],
      'units': [],
    });
    await tester.pumpAndSettle();
    await tester.tap(find.text('Semua status'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ditutup').last);
    await tester.pumpAndSettle();

    client.response = Completer<Map<String, dynamic>>();
    await tester.tap(find.text('Terapkan filter'));
    expect(client.queries.last, {
      'scope': 'mine',
      'page': 1,
      'status': 'CLOSED',
    });
    client.response.complete(
      _page(
        results: [
          {..._request, 'status': 'CLOSED'},
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Ditutup'), findsNWidgets(2));
  });

  for (final width in [390.0, 480.0, 1280.0]) {
    testWidgets('uses one mobile column with a ${width.toInt()} px viewport', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 1400);
      final client = _RequestApiClient();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: RequestBoardPage(service: RequestService(client)),
          ),
        ),
      );
      client.response.complete(
        _page(
          results: [
            _request,
            {..._request, 'id': 11, 'category': 'eggshells'},
          ],
        ),
      );
      await tester.pumpAndSettle();

      final create = tester.getRect(
        find.widgetWithText(FilledButton, '+ Buat request'),
      );
      final search = tester.getRect(find.byType(TextFormField));
      final submit = tester.getRect(
        find.widgetWithText(FilledButton, 'Cari request'),
      );
      final filter = tester.getRect(
        find.widgetWithText(OutlinedButton, 'Filter'),
      );

      final contentWidth = min(width, 480.0) - 40;
      for (final control in [create, search, submit, filter]) {
        expect(control.center.dx, width / 2);
        expect(control.width, contentWidth);
        expect(control.height, 44);
      }
      expect(submit.top - search.bottom, 24);
      expect(filter.top - submit.bottom, 12);
      expect(find.text('Ampas kopi, nasi kotak…'), findsOneWidget);
      expect(find.text('Semua jenis'), findsOneWidget);
      expect(find.text('Semua preferensi'), findsOneWidget);
      expect(find.text('Area'), findsNothing);
      expect(find.text('Saring kebutuhan'), findsNothing);
      expect(find.text('Request Saya'), findsNothing);
      final firstCard = tester.getRect(find.byKey(const ValueKey(10)));
      final secondCard = tester.getRect(find.byKey(const ValueKey(11)));
      expect(firstCard.width, contentWidth);
      expect(secondCard.left, firstCard.left);
      expect(secondCard.top, greaterThan(firstCard.bottom));
    });
  }
}
