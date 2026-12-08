import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_rescue_mobile/api/api_client.dart';
import 'package:food_rescue_mobile/api/api_exception.dart';
import 'package:food_rescue_mobile/screens/request_board_page.dart';
import 'package:food_rescue_mobile/services/request_service.dart';

class _RequestEditClient extends ApiClient {
  final requests = <String>[];
  final patches = <Map<String, dynamic>>[];
  final _request = <String, dynamic>{
    'id': 12,
    'resource_type': 'PACKAGED_FOOD_SURPLUS',
    'category': 'prepared_meal',
    'intended_use': 'HUMAN_CONSUMPTION',
    'quantity_needed': '5.000',
    'quantity_remaining': '5.000',
    'unit': 'box',
    'location': {
      'label': 'Kampus UI',
      'area': 'Depok',
      'latitude': -6.36,
      'longitude': 106.82,
    },
    'valid_until': '2020-01-02T03:00:00Z',
    'status': 'EXPIRED',
    'donate_only': false,
    'max_unit_price': '15000.00',
  };

  @override
  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async {
    requests.add('GET $path');
    return switch (path) {
      '/requests/' => {
        'count': 1,
        'results': [Map.of(_request)],
      },
      '/requests/12/' => Map.of(_request),
      '/auth/csrf/' => {'csrf_token': 'test-token'},
      '/reference-data/' => {
        'resource_types': [
          {'code': 'PACKAGED_FOOD_SURPLUS', 'label': 'Surplus pangan kemasan'},
        ],
        'categories': [
          {
            'code': 'prepared_meal',
            'label': 'Makanan siap saji',
            'resource_type': 'PACKAGED_FOOD_SURPLUS',
          },
          {
            'code': 'bakery',
            'label': 'Roti dan kue',
            'resource_type': 'PACKAGED_FOOD_SURPLUS',
          },
        ],
        'suitabilities': [
          {'code': 'HUMAN_CONSUMPTION', 'label': 'Konsumsi manusia'},
        ],
        'units': [
          {'code': 'box', 'label': 'Box', 'max_decimal_places': 0},
        ],
      },
      _ => throw StateError('Unexpected GET $path'),
    };
  }

  @override
  Future<dynamic> patch(String path, {Object? body}) async {
    expect(path, '/requests/12/');
    expect(requests.last, 'GET /auth/csrf/');
    requests.add('PATCH $path');
    final changes = body as Map<String, dynamic>;
    patches.add(changes);
    if (changes.containsKey('category')) {
      throw ApiException(
        statusCode: 409,
        message: 'Locked',
        errors: const [FieldError(code: 'unit_locked', message: 'Locked')],
      );
    }
    _request.addAll(changes);
    _request['quantity_remaining'] = _request['quantity_needed'];
    return Map.of(_request);
  }
}

void main() {
  testWidgets(
    'edits only changed fields and retains edits after a resource conflict',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 1550);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final client = _RequestEditClient();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RequestBoardPage(service: RequestService(client), mine: true),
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

      await tapText('Kebutuhan Makanan siap saji');
      await tapText('Edit Request');
      final quantityRect = tester.getRect(
        find.byKey(const ValueKey('request-quantity')),
      );
      final unitLabel = tester.getTopLeft(find.text('Satuan'));
      expect(quantityRect.width, 302);
      expect(unitLabel.dx, quantityRect.left);
      expect(unitLabel.dy, greaterThan(quantityRect.bottom));
      expect(find.widgetWithText(TextField, 'Kampus UI'), findsOneWidget);
      expect(find.text('✓ Depok'), findsOneWidget);
      expect(find.text('2 Januari 2020, 10.00 WIB'), findsOneWidget);
      expect(find.text('15000'), findsOneWidget);
      expect(find.text('5'), findsOneWidget);

      await tapText('Simpan perubahan');
      expect(find.text('Belum ada perubahan untuk disimpan.'), findsOneWidget);
      expect(client.patches, isEmpty);

      final quantity = find.byKey(const ValueKey('request-quantity'));
      await tester.enterText(quantity, '7');
      final category = find.widgetWithText(
        DropdownButtonFormField<String>,
        'Makanan siap saji',
      );
      await tester.ensureVisible(category);
      await tester.tap(category);
      await tester.pumpAndSettle();
      await tapText('Roti dan kue');
      await tapText('Simpan perubahan');
      expect(client.patches.single, {
        'category': 'bakery',
        'quantity_needed': '7',
      });
      await tapText('Pulihkan pilihan resource');
      expect(find.text('7'), findsOneWidget);
      expect(find.text('Makanan siap saji'), findsOneWidget);

      await tapText('Simpan perubahan');
      expect(client.patches.last, {'quantity_needed': '7'});
      expect(find.text('Perubahan request tersimpan.'), findsOneWidget);
      expect(find.text('Sisa 7 boks dibutuhkan'), findsOneWidget);

      await tester.tap(find.byTooltip('Menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kembali'));
      await tester.pumpAndSettle();
      expect(find.text('Sisa kebutuhan 7 boks'), findsOneWidget);
    },
  );
}
