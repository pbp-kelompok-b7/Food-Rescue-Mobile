// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:food_rescue_mobile/api/api_client.dart';
import 'package:food_rescue_mobile/screens/reservations/offer_form_page.dart';
import 'package:food_rescue_mobile/services/reservation_service.dart';

class _FakeReservationService extends ReservationService {
  _FakeReservationService() : super(ApiClient());

  final fetchedRequestIds = <int>[];

  Map<String, dynamic> get request => {
    'id': 42,
    'resource_type': 'COMPOSTABLE_FOOD_WASTE',
    'category': 'COFFEE_GROUNDS',
    'intended_use': 'COMPOSTING',
    'quantity_needed': '5.000',
    'quantity_remaining': '5.000',
    'unit': 'kg',
    'location': {'area': 'Bandung'},
    'donate_only': true,
    'max_unit_price': null,
    'valid_until': DateTime.now()
        .add(const Duration(days: 2))
        .toIso8601String(),
    'status': 'OPEN',
    'archived_at': null,
    'owner': {'display_name': 'Kedai Kopi'},
  };

  @override
  @override
  Future<Map<String, dynamic>> browseRequests({
    String? search,
    int page = 1,
  }) async => {
    'count': 1,
    'next': null,
    'results': [request],
  };

  @override
  Future<Map<String, dynamic>> fetchRequest(int id) async {
    fetchedRequestIds.add(id);
    return request;
  }
}

void main() {
  testWidgets('selects a request from the offer flow without entering an ID', (
    tester,
  ) async {
    final service = _FakeReservationService();
    await tester.pumpWidget(MaterialApp(home: OfferFormPage(service: service)));
    await tester.pumpAndSettle();

    expect(find.text('Pilih request'), findsOneWidget);
    expect(find.text('ID request'), findsNothing);
    expect(find.text('COFFEE_GROUNDS'), findsOneWidget);

    await tester.tap(find.text('COFFEE_GROUNDS'));
    await tester.pumpAndSettle();

    expect(service.fetchedRequestIds, [42]);
    expect(find.text('Pilih request lain'), findsOneWidget);
    expect(find.text('Resource yang ditawarkan'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
