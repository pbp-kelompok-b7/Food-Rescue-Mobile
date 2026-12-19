// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:food_rescue_mobile/api/api_client.dart';
import 'package:food_rescue_mobile/models/reservation.dart';
import 'package:food_rescue_mobile/models/user_ref.dart';
import 'package:food_rescue_mobile/screens/reservations/reservation_detail_page.dart';
import 'package:food_rescue_mobile/screens/pickups/schedule_pickup_page.dart';
import 'package:food_rescue_mobile/services/reservation_service.dart';

class _FakeReservationService extends ReservationService {
  _FakeReservationService(this.reservation, this.viewer, {ApiClient? client})
    : super(client ?? ApiClient());

  Reservation reservation;
  final UserRef viewer;
  int listingFetches = 0;
  String? rejectionReason;

  @override
  Future<Reservation> reject({
    required int id,
    required String reason,
    required int expectedVersion,
  }) async {
    rejectionReason = reason;
    return reservation;
  }

  @override
  Future<Reservation> detail(int id) async => reservation;

  @override
  Future<UserRef?> currentViewer() async => viewer;

  @override
  Future<Map<String, dynamic>> fetchListing(int id) async {
    listingFetches++;
    return {'id': id, 'quantity_available': '7'};
  }

  @override
  Future<Reservation> accept({
    required int id,
    required int expectedVersion,
  }) async {
    reservation = Reservation(
      id: reservation.id,
      version: reservation.version + 1,
      status: ReservationStatus.accepted,
      sourceType: reservation.sourceType,
      provider: reservation.provider,
      receiver: reservation.receiver,
      submittedById: reservation.submittedById,
      terms: reservation.terms,
      acceptedSnapshot: reservation.terms,
      listingId: reservation.listingId,
      acceptedAt: DateTime(2026, 10, 10, 11),
      contact: const CounterpartyContact(
        userId: 2,
        whatsappNumber: '+628123456789',
        whatsappUrl: 'https://wa.me/628123456789',
      ),
      createdAt: reservation.createdAt,
    );
    return reservation;
  }
}

class _RecordingPickupClient extends ApiClient {
  _RecordingPickupClient() : super(baseUrl: 'https://example.test/api/v1');

  int csrfBootstraps = 0;
  String? scheduledPath;
  DateTime? scheduledAt;

  @override
  Future<void> bootstrapCsrf() async {
    csrfBootstraps++;
  }

  @override
  Future<dynamic> post(String path, {Object? body}) async {
    scheduledPath = path;
    final payload = body! as Map<String, dynamic>;
    scheduledAt = DateTime.parse(payload['scheduled_at'] as String);
    return {
      'id': 9,
      'reservation_id': 24,
      'scheduled_at': payload['scheduled_at'],
      'status': 'SCHEDULED',
    };
  }
}

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  testWidgets('reviews a claim and shows the accepted agreement', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final service = _FakeReservationService(
      _pendingReservation(),
      const UserRef(
        id: 1,
        displayName: 'Dapur Bu Rani',
        whatsappNumber: '+628111111111',
      ),
    );
    Uri? launchedWhatsApp;
    await tester.pumpWidget(
      MaterialApp(
        home: ReservationDetailPage(
          id: 24,
          service: service,
          whatsAppLauncher: (uri) async {
            launchedWhatsApp = uri;
            return true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Tinjau claim'), findsOneWidget);
    expect(find.text('Jumlah tersedia saat ini'), findsOneWidget);
    expect(find.text('7 box'), findsOneWidget);
    expect(service.listingFetches, 1);

    await tester.tap(find.text('Terima claim'));
    await tester.pumpAndSettle();

    expect(find.text('Kesepakatan diterima'), findsOneWidget);
    expect(find.text('4 box sudah dialokasikan'), findsOneWidget);
    expect(find.text('Batalkan reservasi'), findsOneWidget);
    expect(find.text('Nomor sudah terisi'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Hubungi receiver'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Hubungi receiver'));
    await tester.pumpAndSettle();
    expect(launchedWhatsApp?.host, 'wa.me');
    expect(launchedWhatsApp?.path, '/628123456789');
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

  testWidgets('pickup scheduling reuses the authenticated reservation client', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final client = _RecordingPickupClient();
    final deadline = DateTime.now().add(const Duration(minutes: 30));
    final service = _FakeReservationService(
      _pendingReservation(deadline: deadline),
      const UserRef(
        id: 1,
        displayName: 'Dapur Bu Rani',
        whatsappNumber: '+628111111111',
      ),
      client: client,
    );
    await tester.pumpWidget(
      MaterialApp(home: ReservationDetailPage(id: 24, service: service)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Terima claim'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Atur jadwal pickup'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Atur jadwal pickup'));
    await tester.pumpAndSettle();

    expect(find.text('Atur pickup'), findsWidgets);
    final schedulePage = tester.widget<SchedulePickupPage>(
      find.byType(SchedulePickupPage),
    );
    expect(schedulePage.reservationService, same(service));
    await tester.scrollUntilVisible(
      find.text('Simpan jadwal'),
      150,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan jadwal'));
    await tester.pumpAndSettle();
    expect(client.csrfBootstraps, 1);
    expect(client.scheduledPath, '/reservations/24/pickup/');
    expect(client.scheduledAt!.isAfter(DateTime.now()), isTrue);
    expect(client.scheduledAt!.isBefore(deadline), isTrue);
    expect(find.byType(SchedulePickupPage), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('rejects a claim after confirming the reason', (tester) async {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final service = _FakeReservationService(
      _pendingReservation(),
      const UserRef(id: 1, displayName: 'Dapur Bu Rani'),
    );
    await tester.pumpWidget(
      MaterialApp(home: ReservationDetailPage(id: 24, service: service)),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Tolak claim'));
    await tester.tap(find.text('Tolak claim'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Resource habis');
    await tester.tap(find.text('Lanjutkan'));
    await tester.pumpAndSettle();

    expect(service.rejectionReason, 'Resource habis');
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows when the signed-in user has no WhatsApp number', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final service = _FakeReservationService(
      _pendingReservation(),
      const UserRef(id: 1, displayName: 'Dapur Bu Rani'),
    );
    await tester.pumpWidget(
      MaterialApp(home: ReservationDetailPage(id: 24, service: service)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Terima claim'));
    await tester.pumpAndSettle();

    expect(find.text('Nomor belum diisi'), findsOneWidget);
    expect(
      find.text('Isi nomor WhatsApp di profil agar kontak reservasi siap.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}

Reservation _pendingReservation({DateTime? deadline}) {
  final terms = ReservationTerms(
    raw: const {},
    resourceType: 'FOOD',
    category: 'Makanan kemasan',
    title: 'Nasi kotak surplus',
    condition: 'Tersegel, belum dikonsumsi.',
    location: const {'area': 'Beji, Depok'},
    quantity: '4.000',
    unit: 'box',
    mode: 'DONATE',
    resourceDeadline: (deadline ?? DateTime(2027, 10, 18, 10))
        .toIso8601String(),
  );
  return Reservation(
    id: 24,
    version: 1,
    status: ReservationStatus.pending,
    sourceType: SourceType.listingClaim,
    provider: const UserRef(id: 1, displayName: 'Dapur Bu Rani'),
    receiver: const UserRef(id: 2, displayName: 'Komunitas Berbagi'),
    submittedById: 2,
    terms: terms,
    listingId: 12,
    createdAt: DateTime(2026, 10, 10, 10, 20),
  );
}
