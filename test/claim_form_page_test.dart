// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:food_rescue_mobile/api/api_client.dart';
import 'package:food_rescue_mobile/screens/reservations/claim_form_page.dart';
import 'package:food_rescue_mobile/services/reservation_service.dart';

class _FakeReservationService extends ReservationService {
  _FakeReservationService() : super(ApiClient());

  final fetchedListingIds = <int>[];

  @override
  Future<Map<String, dynamic>> fetchListing(int id) async {
    fetchedListingIds.add(id);
    return {
      'id': id,
      'title': 'Roti surplus',
      'quantity_available': '8.000',
      'unit': 'pcs',
      'mode': 'DONATE',
      'available_until': DateTime.now()
          .add(const Duration(days: 1))
          .toIso8601String(),
      'owner': {'display_name': 'Toko Roti'},
      'location': {'area': 'Bandung'},
    };
  }
}

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  testWidgets('loads the selected listing without asking for its ID', (
    tester,
  ) async {
    final service = _FakeReservationService();
    await tester.pumpWidget(
      MaterialApp(home: ClaimFormPage(listingId: 12, service: service)),
    );
    await tester.pumpAndSettle();

    expect(service.fetchedListingIds, [12]);
    expect(find.text('ID listing'), findsNothing);
    expect(find.text('Roti surplus'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
