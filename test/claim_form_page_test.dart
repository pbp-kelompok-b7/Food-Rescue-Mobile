// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:food_rescue_mobile/api/api_client.dart';
import 'package:food_rescue_mobile/api/api_exception.dart';
import 'package:food_rescue_mobile/models/reservation.dart';
import 'package:food_rescue_mobile/screens/reservations/claim_form_page.dart';
import 'package:food_rescue_mobile/services/reservation_service.dart';

class _FakeReservationService extends ReservationService {
  _FakeReservationService() : super(ApiClient());

  final fetchedListingIds = <int>[];
  int claimCalls = 0;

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

  @override
  Future<Reservation> claimListing({
    required int listingId,
    required String quantity,
  }) async {
    claimCalls++;
    throw ApiException(statusCode: 503, message: 'Unavailable in widget test.');
  }
}

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  testWidgets('loads the selected listing without asking for its ID', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final service = _FakeReservationService();
    await tester.pumpWidget(
      MaterialApp(home: ClaimFormPage(listingId: 12, service: service)),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Roti surplus'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(service.fetchedListingIds, [12]);
    expect(find.text('ID listing'), findsNothing);
    expect(find.text('Roti surplus'), findsOneWidget);
    expect(find.text('Berapa yang kamu butuhkan?'), findsOneWidget);
    expect(find.text('Toko Roti'), findsOneWidget);
    expect(
      find.text('Periksa kondisi dan deadline sebelum mengajukan.'),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.text('Pembayaran dan koordinasi dilakukan langsung antara peserta.'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.text('Pembayaran dan koordinasi dilakukan langsung antara peserta.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('rejects fractional quantities for discrete listing units', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final service = _FakeReservationService();
    await tester.pumpWidget(
      MaterialApp(home: ClaimFormPage(listingId: 12, service: service)),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '1.5');
    await tester.scrollUntilVisible(
      find.widgetWithText(FilledButton, 'Ajukan claim'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Ajukan claim'));
    await tester.pumpAndSettle();

    expect(find.textContaining('bilangan bulat'), findsOneWidget);
    expect(service.claimCalls, 0);
    expect(tester.takeException(), isNull);
  });

  for (final quantity in ['0.5', '1e0']) {
    testWidgets('rejects $quantity for a discrete unit before submission', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final service = _FakeReservationService();
      await tester.pumpWidget(
        MaterialApp(home: ClaimFormPage(listingId: 12, service: service)),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), quantity);
      await tester.scrollUntilVisible(
        find.widgetWithText(FilledButton, 'Ajukan claim'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Ajukan claim'));
      await tester.pumpAndSettle();

      expect(find.textContaining('bilangan bulat'), findsOneWidget);
      expect(service.claimCalls, 0);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('asks for confirmation before submitting a claim', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final service = _FakeReservationService();
    await tester.pumpWidget(
      MaterialApp(home: ClaimFormPage(listingId: 12, service: service)),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '2');
    await tester.scrollUntilVisible(
      find.widgetWithText(FilledButton, 'Ajukan claim'),
      200,
      scrollable: find.byType(Scrollable).first,
    );

    await tester.tap(find.widgetWithText(FilledButton, 'Ajukan claim'));
    await tester.pumpAndSettle();
    expect(find.text('Ajukan claim ini?'), findsOneWidget);
    expect(service.claimCalls, 0);

    await tester.tap(find.text('Periksa kembali'));
    await tester.pumpAndSettle();
    expect(service.claimCalls, 0);

    await tester.tap(find.widgetWithText(FilledButton, 'Ajukan claim'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ya, ajukan claim'));
    await tester.pumpAndSettle();

    expect(service.claimCalls, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('returns to the selected listing from the claim form', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var returnedToListing = false;
    await tester.pumpWidget(
      MaterialApp(
        home: ClaimFormPage(
          listingId: 12,
          service: _FakeReservationService(),
          onBackToListing: () => returnedToListing = true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Kembali ke listing'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Kembali ke listing'));

    expect(returnedToListing, isTrue);
    expect(tester.takeException(), isNull);
  });
}
