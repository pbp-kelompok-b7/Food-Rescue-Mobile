import 'package:flutter_test/flutter_test.dart';

import 'package:food_rescue_mobile/api/api_client.dart';
import 'package:food_rescue_mobile/api/api_exception.dart';
import 'package:food_rescue_mobile/models/reservation.dart';
import 'package:food_rescue_mobile/models/user_ref.dart';
import 'package:food_rescue_mobile/screens/reservations/reservation_inbox_page.dart';
import 'package:food_rescue_mobile/services/reservation_service.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

class _FakeReservationService extends ReservationService {
  _FakeReservationService() : super(ApiClient());

  final requests = <({String? role, String? status, String? sourceType})>[];
  bool expired = false;
  ReservationPage page = const ReservationPage(count: 0, results: []);

  @override
  Future<ReservationPage> list({
    String? role,
    String? status,
    String? sourceType,
    int? page,
    int? pageSize,
  }) async {
    requests.add((role: role, status: status, sourceType: sourceType));
    if (expired) {
      throw ApiException(statusCode: 401, message: 'Session expired');
    }
    return this.page;
  }

  @override
  Future<UserRef?> currentViewer() async =>
      const UserRef(id: 7, displayName: 'Pengguna');
}

void main() {
  testWidgets('signs in again before reloading an expired reservation inbox', (
    tester,
  ) async {
    final service = _FakeReservationService()..expired = true;
    var signIns = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ReservationInboxPage(
            service: service,
            onBrowseListings: _ignoreBrowseListings,
            onSignIn: () async {
              signIns++;
              service.expired = false;
              return true;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final signIn = find.text('Masuk kembali');
    await tester.scrollUntilVisible(signIn, 150);
    await tester.ensureVisible(signIn);
    await tester.tap(signIn);
    await tester.pumpAndSettle();

    expect(signIns, 1);
    expect(service.requests, hasLength(2));
    expect(find.textContaining('Belum ada reservasi.'), findsOneWidget);
  });

  testWidgets('shows an empty state when there are no reservations', (
    tester,
  ) async {
    final service = _FakeReservationService();
    await tester.pumpWidget(_app(service));
    await tester.pumpAndSettle();

    expect(find.textContaining('Belum ada reservasi.'), findsOneWidget);
  });

  testWidgets('applies the selected role filter to the list request', (
    tester,
  ) async {
    final service = _FakeReservationService();
    await tester.pumpWidget(_app(service));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DropdownButtonFormField<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Provider').last);
    await tester.pumpAndSettle();

    expect(service.requests.last.role, 'provider');
  });

  testWidgets('opens the supply listing module from the claim action', (
    tester,
  ) async {
    var openedListings = false;
    await tester.pumpWidget(
      _app(
        _FakeReservationService(),
        onBrowseListings: () => openedListings = true,
      ),
    );
    await tester.pumpAndSettle();

    final inboxScroll = find
        .descendant(
          of: find.byType(ReservationInboxPage),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('Cari listing'),
      200,
      scrollable: inboxScroll,
    );
    await tester.tap(find.text('Cari listing'));

    expect(openedListings, isTrue);
  });
}

Widget _app(
  ReservationService service, {
  VoidCallback onBrowseListings = _ignoreBrowseListings,
}) {
  return MaterialApp(
    home: Scaffold(
      body: ReservationInboxPage(
        service: service,
        onBrowseListings: onBrowseListings,
      ),
    ),
  );
}

void _ignoreBrowseListings() {}
