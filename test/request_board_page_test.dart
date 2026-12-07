import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_rescue_mobile/api/api_client.dart';
import 'package:food_rescue_mobile/api/api_exception.dart';
import 'package:food_rescue_mobile/screens/request_board_page.dart';
import 'package:food_rescue_mobile/screens/reservations/offer_form_page.dart';
import 'package:food_rescue_mobile/services/request_service.dart';
import 'package:food_rescue_mobile/services/reservation_service.dart';

const _request = {
  'id': 10,
  'category': 'coffee_grounds',
  'resource_type': 'COMPOSTABLE_FOOD_WASTE',
  'intended_use': 'COMPOSTING',
  'quantity_needed': '5.000',
  'quantity_remaining': '2.500',
  'unit': 'KG',
  'location': {'area': 'Depok'},
  'valid_until': '2026-12-09T03:00:00Z',
  'status': 'OPEN',
  'donate_only': true,
};

class _RequestApiClient extends ApiClient {
  final calls = <String>[];
  final queries = <Map<String, dynamic>?>[];
  var response = Completer<Map<String, dynamic>>();

  @override
  Future<dynamic> get(String path, {Map<String, dynamic>? query}) {
    calls.add(path);
    queries.add(query);
    return response.future;
  }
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

void main() {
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

    expect(find.text('Ampas kopi'), findsOneWidget);
    expect(find.text('Dibutuhkan: 2,5 kg'), findsOneWidget);
    expect(find.text('Lokasi: Depok'), findsOneWidget);
    expect(
      find.text('Batas permintaan: 09/12/2026, 10.00 WIB'),
      findsOneWidget,
    );
  });

  testWidgets(
    'opens fresh request detail and passes its ID to the offer form',
    (tester) async {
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
      await tester.tap(find.text('Ampas kopi'));
      await tester.pump();
      expect(client.calls, ['/requests/', '/requests/10/']);
      client.response.complete({..._request, 'quantity_remaining': '1.250'});
      await tester.pumpAndSettle();

      expect(find.text('Detail permintaan'), findsOneWidget);
      expect(find.text('Edit Request'), findsNothing);
      expect(find.text('Tutup Request'), findsNothing);
      expect(find.text('Hapus / Arsipkan'), findsNothing);
      expect(find.text('1,25 kg dari 5 kg'), findsOneWidget);
      expect(find.text('Hanya donasi'), findsOneWidget);

      await tester.ensureVisible(find.text('Tawarkan'));
      await tester.tap(find.text('Tawarkan'));
      await tester.pumpAndSettle();

      final form = tester.widget<OfferFormPage>(find.byType(OfferFormPage));
      expect(form.requestId, 10);
      expect(form.service, same(reservationService));
      expect(client.calls.last, '/requests/10/');
    },
  );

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
      await tester.tap(find.text('Ampas kopi'));
      await tester.pump();
      client.response.completeError(
        ApiException(statusCode: 404, message: 'Request not found.'),
      );
      await tester.pumpAndSettle();

      expect(find.text('Permintaan ini sudah tidak tersedia.'), findsOneWidget);
      expect(find.text('Tawarkan'), findsNothing);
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

  testWidgets('applies submitted search and area on page one', (tester) async {
    final client = _RequestApiClient();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: RequestBoardPage(service: RequestService(client))),
      ),
    );
    client.response.complete(_page(next: '?page=2'));
    await tester.pumpAndSettle();

    client.response = Completer<Map<String, dynamic>>();
    await tester.ensureVisible(find.byTooltip('Halaman berikutnya'));
    await tester.tap(find.byTooltip('Halaman berikutnya'));
    expect(client.queries.last, {'page': 2});
    client.response.complete(_page(previous: '?page=1'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, ' a ');
    await tester.tap(find.text('Cari'));
    await tester.pumpAndSettle();
    expect(find.text('Masukkan minimal 2 karakter.'), findsOneWidget);
    expect(client.queries.length, 2);

    client.response = Completer<Map<String, dynamic>>();
    await tester.enterText(find.byType(TextFormField).first, ' ampas ');
    await tester.enterText(find.byType(TextFormField).last, ' Depok ');
    await tester.tap(find.text('Cari'));
    expect(client.queries.last, {'page': 1, 'q': 'ampas', 'area': 'Depok'});
    client.response.complete(_page(results: []));
    await tester.pumpAndSettle();
    expect(find.text('Tidak ada permintaan yang sesuai.'), findsOneWidget);
  });

  testWidgets('keeps applied filters when moving to the next page', (
    tester,
  ) async {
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

    await tester.tap(find.text('Semua jenis'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sisa pangan organik').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Semua preferensi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Donasi saja').last);
    await tester.pumpAndSettle();

    client.response = Completer<Map<String, dynamic>>();
    await tester.ensureVisible(find.text('Terapkan filter'));
    await tester.tap(find.text('Terapkan filter'));
    const filters = {
      'resource_type': 'COMPOSTABLE_FOOD_WASTE',
      'donate_only': 'true',
    };
    expect(client.queries.last, {'page': 1, ...filters});
    client.response.complete(_page(next: '?page=2'));
    await tester.pumpAndSettle();

    client.response = Completer<Map<String, dynamic>>();
    await tester.ensureVisible(find.byTooltip('Halaman berikutnya'));
    await tester.tap(find.byTooltip('Halaman berikutnya'));
    expect(client.queries.last, {'page': 2, ...filters});
    client.response.complete(_page(previous: '?page=1'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Halaman 2'));
    expect(find.text('Halaman 2'), findsOneWidget);
  });
}
