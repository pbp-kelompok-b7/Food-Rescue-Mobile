import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_rescue_mobile/api/api_client.dart';
import 'package:food_rescue_mobile/api/api_exception.dart';
import 'package:food_rescue_mobile/data/resource_updates.dart';
import 'package:food_rescue_mobile/models/pickup.dart';
import 'package:food_rescue_mobile/models/reservation.dart';
import 'package:food_rescue_mobile/models/user_ref.dart';
import 'package:food_rescue_mobile/screens/pickups/pickup_list_page.dart';
import 'package:food_rescue_mobile/screens/pickups/pickup_role.dart';
import 'package:food_rescue_mobile/services/pickup_service.dart';
import 'package:food_rescue_mobile/services/reservation_service.dart';

void main() {
  testWidgets('shows a spinner while fetching and hides the empty state', (
    tester,
  ) async {
    final pendingPage = Completer<PickupPageData>();
    final pickups = _FakePickupService()..listResult = pendingPage.future;
    final reservations = _FakeReservationService();

    await tester.pumpWidget(_app(pickups, reservations));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Belum ada pickup'), findsNothing);

    pendingPage.complete(const PickupPageData(count: 0, results: []));
    await tester.pumpAndSettle();
  });

  testWidgets('shows pickup cards and opens the selected pickup detail', (
    tester,
  ) async {
    final pickup = _pickup();
    final pickups = _FakePickupService()
      ..page = PickupPageData(count: 1, results: [pickup]);
    final reservations = _FakeReservationService()
      ..detailResult = _acceptedReservation();

    await tester.pumpWidget(_app(pickups, reservations));
    await tester.pumpAndSettle();

    expect(find.text('PICKUP-004'), findsOneWidget);
    expect(find.text('Lihat detail pickup'), findsOneWidget);

    final detailButton = find.text('Lihat detail pickup');
    await tester.ensureVisible(detailButton);
    await tester.pumpAndSettle();
    await tester.tap(detailButton);
    await tester.pumpAndSettle();

    expect(find.byTooltip('Akun saya'), findsOneWidget);
    expect(find.text('Pickup terjadwal'), findsOneWidget);
    expect(pickups.detailRequests, [4]);
  });

  testWidgets('shows empty state only when pickup and unscheduled reservation '
      'lists are empty and a session exists', (tester) async {
    final pickups = _FakePickupService();
    final reservations = _FakeReservationService();

    await tester.pumpWidget(_app(pickups, reservations));
    await tester.pumpAndSettle();

    expect(find.text('Belum ada pickup'), findsOneWidget);
    expect(reservations.listRequests, hasLength(1));
    expect(reservations.listRequests.single.status, 'ACCEPTED');
  });

  testWidgets(
    'does not show empty state while an accepted reservation awaits scheduling',
    (tester) async {
      final pickups = _FakePickupService();
      final reservations = _FakeReservationService()
        ..listResult = ReservationPage(
          count: 1,
          results: [_acceptedReservation()],
        );

      await tester.pumpWidget(_app(pickups, reservations));
      await tester.pumpAndSettle();

      expect(find.text('Belum ada pickup'), findsNothing);
    },
  );

  testWidgets('does not show empty state when pickup fetch fails', (
    tester,
  ) async {
    final pendingPage = Completer<PickupPageData>();
    final pickups = _FakePickupService()..listResult = pendingPage.future;
    final reservations = _FakeReservationService();

    await tester.pumpWidget(_app(pickups, reservations));
    pendingPage.completeError(_networkError());
    await tester.pumpAndSettle();

    expect(find.text('Belum ada pickup'), findsNothing);
    expect(
      find.textContaining('Tidak dapat terhubung ke server'),
      findsOneWidget,
    );
  });

  testWidgets('does not show empty state without a session', (tester) async {
    final pickups = _FakePickupService();
    final reservations = _FakeReservationService()..viewer = null;

    await tester.pumpWidget(_app(pickups, reservations));
    await tester.pumpAndSettle();

    expect(find.text('Belum ada pickup'), findsNothing);
    expect(reservations.listRequests, isEmpty);
  });

  testWidgets(
    'does not show empty state when unscheduled reservations fail to load',
    (tester) async {
      final pickups = _FakePickupService();
      final reservations = _FakeReservationService()
        ..listError = _networkError();

      await tester.pumpWidget(_app(pickups, reservations));
      await tester.pumpAndSettle();

      expect(find.text('Belum ada pickup'), findsNothing);
    },
  );

  testWidgets('status and role filters refetch with selected parameters', (
    tester,
  ) async {
    final pickups = _FakePickupService();
    final reservations = _FakeReservationService();
    await tester.pumpWidget(_app(pickups, reservations));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DropdownButtonFormField<PickupStatus?>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Terjadwal').last);
    await tester.pumpAndSettle();
    expect(pickups.listRequests.last.status, PickupStatus.scheduled);

    await tester.tap(find.byType(DropdownButtonFormField<PickupRole?>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Provider').last);
    await tester.pumpAndSettle();
    expect(pickups.listRequests.last.role, 'provider');
    expect(pickups.listRequests.last.status, PickupStatus.scheduled);
  });

  testWidgets(
    'keeps the latest pickup filter result when responses finish out of order',
    (tester) async {
      final pickups = _FakePickupService();
      await tester.pumpWidget(_app(pickups, _FakeReservationService()));
      await tester.pumpAndSettle();
      final older = Completer<PickupPageData>();
      final newer = Completer<PickupPageData>();
      pickups.listResult = older.future;
      await tester.tap(find.byType(DropdownButtonFormField<PickupStatus?>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Terjadwal').last);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      pickups.listResult = newer.future;
      await tester.tap(find.byType(DropdownButtonFormField<PickupStatus?>));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Selesai').last);
      await tester.pump();
      newer.complete(const PickupPageData(count: 0, results: []));
      await tester.pumpAndSettle();
      older.complete(PickupPageData(count: 1, results: [_pickup()]));
      await tester.pumpAndSettle();
      expect(pickups.listRequests.last.status, PickupStatus.completed);
      expect(find.text('PICKUP-004'), findsNothing);
      expect(find.text('Belum ada pickup'), findsOneWidget);
    },
  );

  testWidgets('reloads pickups when another module changes a reservation', (
    tester,
  ) async {
    final pickups = _FakePickupService();
    await tester.pumpWidget(_app(pickups, _FakeReservationService()));
    await tester.pumpAndSettle();
    pickups.page = PickupPageData(count: 1, results: [_pickup()]);
    ResourceUpdates.instance.didWrite('/reservations/12/pickup/');
    await tester.pumpAndSettle();
    expect(find.text('PICKUP-004'), findsOneWidget);
    expect(pickups.listRequests.length, 2);
  });

  testWidgets('signs in again before reloading an expired pickup list', (
    tester,
  ) async {
    final pickups = _FakePickupService()
      ..listError = ApiException(statusCode: 401, message: 'Session expired');
    var signIns = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PickupListPage(
            pickupService: pickups,
            reservationService: _FakeReservationService(),
            onSignIn: () async {
              signIns++;
              pickups.listError = null;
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
    expect(pickups.listRequests, hasLength(2));
    expect(signIn, findsNothing);
  });

  testWidgets('pull to refresh fetches the pickup list again', (tester) async {
    final pickups = _FakePickupService();
    final reservations = _FakeReservationService();
    await tester.pumpWidget(_app(pickups, reservations));
    await tester.pumpAndSettle();
    final previousCalls = pickups.listRequests.length;

    await tester.drag(find.byType(ListView), const Offset(0, 500));
    await tester.pumpAndSettle();

    expect(pickups.listRequests, hasLength(previousCalls + 1));
  });
}

Widget _app(PickupService pickups, ReservationService reservations) =>
    MaterialApp(
      home: Scaffold(
        body: PickupListPage(
          pickupService: pickups,
          reservationService: reservations,
        ),
      ),
    );

Pickup _pickup() => Pickup(
  id: 4,
  reservationId: 12,
  scheduledAt: DateTime.utc(2026, 12, 9, 12),
  location: const {'label': 'Balai Warga', 'area': 'Depok'},
  instructions: 'Temui di pintu depan.',
);

Reservation _acceptedReservation({ReservationPickup? pickup}) => Reservation(
  id: 12,
  version: 1,
  status: ReservationStatus.accepted,
  sourceType: SourceType.listingClaim,
  provider: const UserRef(id: 7, displayName: 'Dapur Rani'),
  receiver: const UserRef(id: 8, displayName: 'Komunitas Berbagi'),
  submittedById: 8,
  terms: const ReservationTerms(raw: {}),
  acceptedSnapshot: ReservationTerms(
    raw: const {},
    resourceType: 'PACKAGED_FOOD',
    title: 'Nasi kotak surplus',
    resourceDeadline: DateTime.now()
        .add(const Duration(days: 3))
        .toIso8601String(),
    location: const {'label': 'Balai Warga', 'area': 'Depok'},
  ),
  pickup: pickup,
);

ApiException _networkError() =>
    ApiException(statusCode: 0, message: 'Network error', isNetworkError: true);

class _FakePickupService extends PickupService {
  _FakePickupService() : super(ApiClient());

  final listRequests = <({String? role, PickupStatus? status, int page})>[];
  final detailRequests = <int>[];
  PickupPageData page = const PickupPageData(count: 0, results: []);
  Future<PickupPageData>? listResult;
  ApiException? listError;

  @override
  Future<PickupPageData> list({
    String? role,
    PickupStatus? status,
    int page = 1,
    int pageSize = 20,
  }) {
    listRequests.add((role: role, status: status, page: page));
    final error = listError;
    if (error != null) return Future.error(error);
    return listResult ?? Future.value(this.page);
  }

  @override
  Future<Pickup> detail(int id) async {
    detailRequests.add(id);
    return _pickup();
  }
}

class _FakeReservationService extends ReservationService {
  _FakeReservationService() : super(ApiClient());

  final listRequests = <({String? role, String? status})>[];
  UserRef? viewer = const UserRef(id: 7, displayName: 'Pengguna');
  ReservationPage listResult = const ReservationPage(count: 0, results: []);
  Object? listError;
  Reservation detailResult = _acceptedReservation();

  @override
  Future<UserRef?> currentViewer() async => viewer;

  @override
  Future<ReservationPage> list({
    String? role,
    String? status,
    String? sourceType,
    int? page,
    int? pageSize,
  }) async {
    listRequests.add((role: role, status: status));
    if (listError != null) throw listError!;
    return listResult;
  }

  @override
  Future<Reservation> detail(int id) async => detailResult;
}
