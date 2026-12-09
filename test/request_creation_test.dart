import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_rescue_mobile/api/api_client.dart';
import 'package:food_rescue_mobile/api/api_exception.dart';
import 'package:food_rescue_mobile/screens/request_board_page.dart';
import 'package:food_rescue_mobile/screens/requests/request_location_page.dart';
import 'package:food_rescue_mobile/services/request_service.dart';
import 'package:food_rescue_mobile/services/reservation_service.dart';

class _RequestCreationClient extends ApiClient {
  final calls = <String>[];
  Map<String, dynamic>? createdBody;
  bool signedIn = false;

  @override
  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async {
    calls.add('GET $path${query?['scope'] == 'mine' ? ' mine' : ''}');
    if (path == '/auth/session/') {
      return {
        'authenticated': signedIn,
        'user': signedIn ? {'id': 22, 'display_name': 'Receiver'} : null,
      };
    }
    if (path == '/auth/csrf/') return {'csrf_token': 'test-token'};
    if (path == '/reference-data/') {
      return {
        'resource_types': [
          {'code': 'COMPOSTABLE_FOOD_WASTE', 'label': 'Bahan organik'},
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
      };
    }
    if (path == '/locations/suggestions/') {
      expect(query, {'q': 'Depok'});
      return {
        'results': [
          {
            'label': 'Kampus UI',
            'area': 'Depok',
            'latitude': -6.36,
            'longitude': 106.82,
            'attribution': '© OpenStreetMap contributors',
          },
        ],
      };
    }
    if (path == '/requests/10/') return _createdRequest();
    if (query?['scope'] == 'mine' && !signedIn) {
      throw ApiException(statusCode: 401, message: 'Login required.');
    }
    return {
      'count': createdBody == null ? 0 : 1,
      'results': [if (createdBody != null) _createdRequest()],
    };
  }

  Map<String, dynamic> _createdRequest() => {
    ...createdBody!,
    'id': 10,
    'owner': {'id': 22, 'display_name': 'Receiver'},
    'status': 'OPEN',
    'quantity_remaining': createdBody!['quantity_needed'],
  };

  @override
  Future<dynamic> post(String path, {Object? body}) async {
    calls.add('POST $path');
    if (path == '/auth/login/') {
      expect(calls[calls.length - 2], 'GET /auth/csrf/');
      expect(body, {
        'email': 'receiver@example.test',
        'password': 'test-password',
      });
      signedIn = true;
      return {'id': 22, 'display_name': 'Receiver'};
    }
    expect(path, '/requests/');
    expect(signedIn, isTrue);
    expect(calls[calls.length - 2], 'GET /auth/csrf/');
    createdBody = body as Map<String, dynamic>;
    return _createdRequest();
  }
}

Map<String, dynamic> _locationResult(String name) => {
  'results': [
    {
      'label': name,
      'area': 'Depok',
      'latitude': -6.36,
      'longitude': 106.82,
      'attribution': '© OpenStreetMap contributors',
    },
  ],
};

class _SuggestionsClient extends ApiClient {
  final calls = <(String, String)>[];
  final pending = <String, Completer<dynamic>>{};

  @override
  Future<dynamic> get(String path, {Map<String, dynamic>? query}) {
    final term = query?['q'] as String;
    calls.add((path, term));
    if (path == '/locations/search/') {
      return Future.value(_locationResult('Hasil pencarian'));
    }
    final request = Completer<dynamic>();
    pending[term] = request;
    return request.future;
  }
}

void main() {
  testWidgets('shows results only for the latest location query', (
    tester,
  ) async {
    final client = _SuggestionsClient();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RequestLocationInput(
            service: RequestService(client),
            label: 'Lokasi',
            onChanged: (_) {},
          ),
        ),
      ),
    );
    final field = find.widgetWithText(TextField, 'Alamat atau area');
    await tester.enterText(field, 'Dep');
    await tester.pump(const Duration(seconds: 1));
    await tester.enterText(field, 'Kampus UI');
    await tester.pump(const Duration(seconds: 1));

    client.pending['Kampus UI']!.complete(_locationResult('Kampus UI'));
    await tester.pump();
    client.pending['Dep']!.complete(_locationResult('Hasil lama'));
    await tester.pump();
    expect(find.widgetWithText(ListTile, 'Kampus UI'), findsOneWidget);
    expect(find.text('Hasil lama'), findsNothing);
  });

  testWidgets(
    'uses button search only when explicitly requested after suggestions fail',
    (tester) async {
      final client = _SuggestionsClient();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RequestLocationInput(
              service: RequestService(client),
              label: 'Lokasi',
              onChanged: (_) {},
            ),
          ),
        ),
      );
      final field = find.widgetWithText(TextField, 'Alamat atau area');
      await tester.enterText(field, 'Depok');
      await tester.pump(const Duration(seconds: 1));
      client.pending['Depok']!.completeError(
        ApiException(statusCode: 503, message: 'Unavailable'),
      );
      await tester.pumpAndSettle();
      expect(client.calls, [('/locations/suggestions/', 'Depok')]);

      await tester.tap(find.text('Cari alamat'));
      await tester.pumpAndSettle();
      expect(client.calls.last, ('/locations/search/', 'Depok'));
      expect(find.text('Hasil pencarian'), findsOneWidget);
    },
  );

  testWidgets('signs in a guest before creation and reloads the board', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 1550);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final client = _RequestCreationClient();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RequestBoardPage(
            service: RequestService(client),
            reservationService: ReservationService(client),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> tapText(String text) async {
      final finder = find.text(text).last;
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> tapDropdown(String hint) async {
      final field = find.widgetWithText(DropdownButtonFormField<String>, hint);
      await tester.ensureVisible(field);
      await tester.tap(field);
      await tester.pumpAndSettle();
    }

    await tapText('+ Buat request');
    expect(find.text('Masuk ke Food Rescue'), findsOneWidget);
    expect(client.createdBody, isNull);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'receiver@example.test',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Kata sandi'),
      'test-password',
    );
    await tapText('Masuk');

    final create = tester.getRect(
      find.widgetWithText(FilledButton, 'Terbitkan request'),
    );
    final cancel = tester.getRect(find.widgetWithText(OutlinedButton, 'Batal'));
    expect(create.width, 508);
    expect(create.center.dx, 640);
    expect(cancel.left, create.left);
    expect(cancel.top, greaterThan(create.bottom));

    await tapText('Terbitkan request');
    expect(find.text('Isi jumlah kebutuhan.'), findsOneWidget);
    expect(client.createdBody, isNull);
    await tester.enterText(
      find.byKey(const ValueKey('request-title')),
      'Ampas kopi untuk kebun',
    );
    await tester.enterText(
      find.byKey(const ValueKey('request-description')),
      'Untuk kompos komunitas.',
    );
    await tapText('Bahan organik');
    await tapDropdown('Pilih kategori');
    await tapText('Ampas kopi');
    await tapDropdown('Pilih peruntukan');
    await tapText('Kompos');
    await tapDropdown('Pilih satuan');
    await tapText('Kilogram');
    await tester.enterText(
      find.byKey(const ValueKey('request-quantity')),
      '2,5',
    );
    await tapText('Batas harga');
    expect(find.text('Batas harga per satuan'), findsOneWidget);
    await tapText('Donasi saja');
    expect(find.text('Batas harga per satuan'), findsNothing);

    final location = find.widgetWithText(TextField, 'Alamat atau area');
    await tester.ensureVisible(location);
    await tester.enterText(location, 'De');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(location, 'Depok');
    await tester.pump(const Duration(milliseconds: 999));
    expect(client.calls, isNot(contains('GET /locations/suggestions/')));
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pumpAndSettle();
    await tapText('Kampus UI');
    await tapText('Pilih tanggal dan jam (WIB)');
    await tapText('OK');
    await tapText('OK');
    await tapText('Terbitkan request');

    expect(client.createdBody, {
      'title': 'Ampas kopi untuk kebun',
      'description': 'Untuk kompos komunitas.',
      'resource_type': 'COMPOSTABLE_FOOD_WASTE',
      'category': 'coffee_grounds',
      'intended_use': 'COMPOSTING',
      'quantity_needed': '2.5',
      'unit': 'kg',
      'location': {
        'label': 'Kampus UI',
        'area': 'Depok',
        'latitude': -6.36,
        'longitude': 106.82,
      },
      'donate_only': true,
      'max_unit_price': null,
      'valid_until': endsWith('Z'),
    });
    final validUntil = DateTime.parse(
      client.createdBody!['valid_until'] as String,
    );
    expect(validUntil.isAfter(DateTime.now()), isTrue);
    expect(client.calls, [
      'GET /requests/',
      'GET /auth/session/',
      'GET /auth/csrf/',
      'POST /auth/login/',
      'GET /reference-data/',
      'GET /locations/suggestions/',
      'GET /auth/csrf/',
      'POST /requests/',
      'GET /requests/',
    ]);
    expect(find.text('Request berhasil dibuat.'), findsOneWidget);
    expect(find.text('OPEN'), findsOneWidget);
    await tapText('Ampas kopi untuk kebun');
    expect(find.text('Ampas kopi untuk kebun'), findsWidgets);
    expect(find.text('Untuk kompos komunitas.'), findsWidgets);
    expect(
      find.widgetWithText(FilledButton, 'Tawarkan resource'),
      findsNothing,
    );
  });
}
