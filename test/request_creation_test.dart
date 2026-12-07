import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_rescue_mobile/api/api_client.dart';
import 'package:food_rescue_mobile/api/api_exception.dart';
import 'package:food_rescue_mobile/screens/request_board_page.dart';
import 'package:food_rescue_mobile/services/request_service.dart';

class _RequestCreationClient extends ApiClient {
  final calls = <String>[];
  Map<String, dynamic>? createdBody;
  bool signedIn = false;

  @override
  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async {
    calls.add('GET $path${query?['scope'] == 'mine' ? ' mine' : ''}');
    if (path == '/auth/csrf/') return {'csrf_token': 'test-token'};
    if (path == '/reference-data/') {
      return {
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
      };
    }
    if (path == '/locations/search/') {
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
    'status': 'OPEN',
    'quantity_remaining': createdBody!['quantity_needed'],
  };

  @override
  Future<dynamic> post(String path, {Object? body}) async {
    calls.add('POST $path');
    expect(path, '/requests/');
    expect(signedIn, isTrue);
    expect(calls[calls.length - 2], 'GET /auth/csrf/');
    createdBody = body as Map<String, dynamic>;
    return _createdRequest();
  }
}

void main() {
  testWidgets(
    'requires a session, creates a request, and refreshes owned requests',
    (tester) async {
      tester.view.physicalSize = const Size(750, 1300);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final client = _RequestCreationClient();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RequestBoardPage(service: RequestService(client)),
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

      await tapText('Request Saya');
      expect(find.text('Buat Request'), findsNothing);
      expect(
        find.text('Masuk untuk melihat dan membuat request milikmu.'),
        findsOneWidget,
      );
      client.signedIn = true;
      await tapText('Muat ulang');
      expect(find.text('Kamu belum punya request.'), findsOneWidget);
      await tapText('Buat Request');

      await tapText('Simpan Request');
      expect(find.text('Isi jumlah kebutuhan.'), findsOneWidget);
      expect(client.createdBody, isNull);
      await tapText('Jenis resource');
      await tapText('Sisa pangan organik');
      await tapText('Kategori');
      await tapText('Ampas kopi');
      await tapText('Peruntukan');
      await tapText('Kompos');
      await tapText('Satuan');
      await tapText('Kilogram');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Jumlah kebutuhan'),
        '2,5',
      );
      await tapText('Hanya donasi');

      await tapText('Lokasi');
      await tester.enterText(
        find.widgetWithText(TextField, 'Alamat atau area'),
        'Depok',
      );
      await tapText('Cari lokasi');
      await tapText('Kampus UI');
      await tapText('Batas waktu (WIB)');
      await tapText('OK');
      await tapText('OK');
      await tapText('Simpan Request');

      expect(client.createdBody, {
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
        'GET /requests/ mine',
        'GET /requests/ mine',
        'GET /reference-data/',
        'GET /locations/search/',
        'GET /auth/csrf/',
        'POST /requests/',
        'GET /requests/ mine',
      ]);
      expect(find.text('Request berhasil dibuat.'), findsOneWidget);
      expect(find.text('Terbuka'), findsOneWidget);
      await tapText('Ampas kopi');
      expect(find.text('Detail permintaan'), findsOneWidget);
      expect(find.text('Tawarkan'), findsNothing);
    },
  );
}
