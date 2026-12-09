import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_rescue_mobile/api/api_client.dart';
import 'package:food_rescue_mobile/api/api_exception.dart';
import 'package:food_rescue_mobile/screens/request_board_page.dart';
import 'package:food_rescue_mobile/services/request_service.dart';
import 'package:food_rescue_mobile/services/reservation_service.dart';

class _RequestActionsClient extends ApiClient {
  final calls = <String>[];
  final bool archiveOnDelete;
  bool staleClose = false;
  bool removed = false;

  _RequestActionsClient({this.archiveOnDelete = false});

  final _request = <String, dynamic>{
    'id': 12,
    'resource_type': 'PACKAGED_FOOD_SURPLUS',
    'category': 'prepared_meal',
    'intended_use': 'HUMAN_CONSUMPTION',
    'quantity_needed': '5.000',
    'quantity_remaining': '5.000',
    'unit': 'box',
    'location': {'area': 'Depok'},
    'valid_until': DateTime.now()
        .toUtc()
        .add(const Duration(days: 1))
        .toIso8601String(),
    'status': 'OPEN',
    'donate_only': false,
  };

  @override
  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async {
    calls.add('GET $path');
    if (path == '/requests/') {
      expect(query?['scope'], 'mine');
      return {
        'count': removed ? 0 : 1,
        'results': [if (!removed) Map.of(_request)],
      };
    }
    if (path == '/requests/12/') return Map.of(_request);
    if (path == '/reservations/') return {'count': 0, 'results': []};
    if (path == '/auth/session/') {
      return {
        'authenticated': true,
        'user': {'id': 1, 'display_name': 'Pemilik'},
      };
    }
    if (path == '/auth/csrf/') return {'csrf_token': 'test-token'};
    throw StateError('Unexpected GET $path');
  }

  @override
  Future<dynamic> post(String path, {Object? body}) async {
    expect(calls.last, 'GET /auth/csrf/');
    expect(path, '/requests/12/close/');
    expect(body, {'reason': 'Kebutuhan sudah tidak diperlukan.'});
    calls.add('POST $path');
    _request['status'] = 'CLOSED';
    if (staleClose) {
      throw ApiException(
        statusCode: 409,
        message: 'Already closed.',
        errors: const [
          FieldError(code: 'invalid_transition', message: 'Already closed.'),
        ],
      );
    }
    return Map.of(_request);
  }

  @override
  Future<dynamic> delete(String path) async {
    expect(calls.last, 'GET /auth/csrf/');
    expect(path, '/requests/12/');
    calls.add('DELETE $path');
    if (archiveOnDelete) {
      _request['status'] = 'CLOSED';
      _request['archived_at'] = DateTime.now().toUtc().toIso8601String();
    } else {
      removed = true;
    }
    return null;
  }
}

Future<void> _openOwnedRequest(
  WidgetTester tester,
  _RequestActionsClient client, {
  VoidCallback? onBrowseListings,
}) async {
  tester.view.physicalSize = const Size(1280, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: RequestBoardPage(
          service: RequestService(client),
          reservationService: ReservationService(client),
          mine: true,
          onBrowseListings: onBrowseListings,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await _tap(tester, 'Kebutuhan Makanan siap saji');
}

Future<void> _tap(WidgetTester tester, String label) async {
  final button = find.text(label);
  if (!tester.any(button)) {
    await tester.scrollUntilVisible(
      button,
      160,
      scrollable: find.byType(Scrollable).last,
    );
  } else {
    await tester.ensureVisible(button.last);
  }
  await tester.pumpAndSettle();
  await tester.tap(button.last);
  await tester.pumpAndSettle();
}

Future<void> _fillReason(WidgetTester tester) => tester.enterText(
  find.widgetWithText(TextFormField, 'Alasan penutupan'),
  '  Kebutuhan sudah tidak diperlukan.  ',
);

void main() {
  testWidgets(
    'Cari listing from request reservations invokes Supply navigation',
    (tester) async {
      var navigated = false;
      await _openOwnedRequest(
        tester,
        _RequestActionsClient(),
        onBrowseListings: () => navigated = true,
      );
      await _tap(tester, 'Buka Reservasi');
      await _tap(tester, 'Cari listing');
      expect(navigated, isTrue);
      expect(find.text('Cari listing'), findsNothing);
    },
  );

  testWidgets('closing requires a reason and refreshes detail and own list', (
    tester,
  ) async {
    final client = _RequestActionsClient();
    await _openOwnedRequest(tester, client);
    await _tap(tester, 'Tutup Request');
    final cancel = tester.getRect(find.widgetWithText(OutlinedButton, 'Batal'));
    final confirm = tester.getRect(
      find.widgetWithText(FilledButton, 'Ya, tutup request'),
    );
    expect(cancel.left, confirm.left);
    expect(confirm.top, greaterThan(cancel.bottom));
    await _tap(tester, 'Ya, tutup request');
    expect(
      find.text('Isi alasan penutupan sepanjang 1–1000 karakter.'),
      findsOneWidget,
    );
    expect(client.calls, ['GET /requests/', 'GET /requests/12/']);

    await _fillReason(tester);
    await _tap(tester, 'Ya, tutup request');
    expect(find.text('Request berhasil ditutup.'), findsOneWidget);
    expect(find.text('CLOSED'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Hapus / Arsipkan'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Tutup Request'), findsNothing);
    expect(find.text('Hapus / Arsipkan'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('← Kembali'),
      -230,
      scrollable: find.byType(Scrollable).last,
    );
    await _tap(tester, '← Kembali');
    await tester.pumpAndSettle();
    expect(find.text('Ditutup'), findsOneWidget);
  });

  testWidgets('close conflict reloads current status without showing success', (
    tester,
  ) async {
    final client = _RequestActionsClient()..staleClose = true;
    await _openOwnedRequest(tester, client);
    await _tap(tester, 'Tutup Request');
    await _fillReason(tester);
    await _tap(tester, 'Ya, tutup request');
    expect(find.text('Request berhasil ditutup.'), findsNothing);
    expect(find.text('Ya, tutup request'), findsNothing);
    await _tap(tester, 'Muat ulang detail');
    expect(find.text('CLOSED'), findsOneWidget);
    expect(find.text('Tutup Request'), findsNothing);
  });

  for (final archive in [false, true]) {
    testWidgets('delete confirmation refreshes the list (archive: $archive)', (
      tester,
    ) async {
      final client = _RequestActionsClient(archiveOnDelete: archive);
      await _openOwnedRequest(tester, client);
      await _tap(tester, 'Hapus / Arsipkan');
      await _tap(tester, 'Batal');
      expect(client.calls, ['GET /requests/', 'GET /requests/12/']);

      await _tap(tester, 'Hapus / Arsipkan');
      await _tap(tester, 'Ya, hapus / arsipkan');
      expect(find.text('Butuh makanan siap saji'), findsNothing);
      expect(
        find.text('Request berhasil dihapus atau diarsipkan.'),
        findsOneWidget,
      );
      expect(client.calls, [
        'GET /requests/',
        'GET /requests/12/',
        'GET /auth/csrf/',
        'DELETE /requests/12/',
        'GET /requests/',
      ]);
      if (archive) {
        expect(find.text('Diarsipkan'), findsOneWidget);
        await _tap(tester, 'Kebutuhan Makanan siap saji');
        await tester.drag(find.byType(ListView).last, const Offset(0, -400));
        await tester.pumpAndSettle();
        expect(find.text('Hapus / Arsipkan'), findsNothing);
        expect(find.text('Tutup Request'), findsNothing);
      } else {
        expect(find.text('Kamu belum punya request.'), findsOneWidget);
      }
    });
  }
}
