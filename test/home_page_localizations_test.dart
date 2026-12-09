// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:food_rescue_mobile/api/api_client.dart';
import 'package:food_rescue_mobile/data/food_rescue_api.dart';
import 'package:food_rescue_mobile/models/reservation.dart';
import 'package:food_rescue_mobile/models/user_ref.dart';
import 'package:food_rescue_mobile/screens/home_page.dart';
import 'package:food_rescue_mobile/screens/reservations/reservation_inbox_page.dart';
import 'package:food_rescue_mobile/services/reservation_service.dart';

void main() {
  testWidgets('an existing session opens activities from the account menu', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: HomePage(
          api: _SignedInApi(),
          reservationService: _SignedInReservations(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'food rescue'), findsOneWidget);
    expect(tester.getSize(find.byType(AppBar)).width, 480);
    await tester.tap(find.byTooltip('Buka navigasi'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'Reservasi'), findsNothing);
    await tester.tap(find.byTooltip('Akun saya'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Reservasi'));
    await tester.pumpAndSettle();

    expect(find.text('Reservasi saya'), findsOneWidget);
    expect(find.byTooltip('Akun saya'), findsOneWidget);
    final reservationScroll = find
        .descendant(
          of: find.byType(ReservationInboxPage),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('Periksa kondisi sebelum reservasi.'),
      240,
      scrollable: reservationScroll,
    );
    expect(find.text('Periksa kondisi sebelum reservasi.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _SignedInApi extends FoodRescueApi {
  _SignedInApi() : super('http://127.0.0.1/api/v1/', null);

  @override
  Future<Json?> session() async => {'id': 7, 'display_name': 'Pengguna'};
}

class _SignedInReservations extends ReservationService {
  _SignedInReservations() : super(ApiClient());

  @override
  Future<UserRef?> currentViewer() async =>
      const UserRef(id: 7, displayName: 'Pengguna');

  @override
  Future<ReservationPage> list({
    String? role,
    String? status,
    String? sourceType,
    int? page,
    int? pageSize,
  }) async => const ReservationPage(count: 0, results: []);
}
