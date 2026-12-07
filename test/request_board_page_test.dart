import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_rescue_mobile/api/api_client.dart';
import 'package:food_rescue_mobile/api/api_exception.dart';
import 'package:food_rescue_mobile/screens/request_board_page.dart';
import 'package:food_rescue_mobile/services/request_service.dart';

class _RequestApiClient extends ApiClient {
  final calls = <String>[];
  var response = Completer<Map<String, dynamic>>();

  @override
  Future<dynamic> get(String path, {Map<String, dynamic>? query}) {
    calls.add(path);
    return response.future;
  }
}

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

    client.response.complete({
      'results': [
        {
          'id': 10,
          'category': 'coffee_grounds',
          'quantity_remaining': '2.500',
          'unit': 'KG',
          'location': {'area': 'Depok'},
          'valid_until': '2026-12-09T03:00:00Z',
        },
      ],
    });
    await tester.pumpAndSettle();

    expect(find.text('Ampas kopi'), findsOneWidget);
    expect(find.text('Dibutuhkan: 2,5 kg'), findsOneWidget);
    expect(find.text('Lokasi: Depok'), findsOneWidget);
    expect(
      find.text('Batas permintaan: 09/12/2026, 10.00 WIB'),
      findsOneWidget,
    );
  });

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

    client.response.complete({'results': []});
    await tester.pumpAndSettle();

    expect(find.text('Belum ada permintaan aktif.'), findsOneWidget);
    expect(find.text('Coba lagi'), findsNothing);
  });
}
