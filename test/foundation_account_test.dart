import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_rescue_mobile/data/food_rescue_api.dart';
import 'package:food_rescue_mobile/data/resource_updates.dart';
import 'package:food_rescue_mobile/screens/account_page.dart';
import 'package:food_rescue_mobile/theme/app_theme.dart';
import 'package:food_rescue_mobile/screens/dashboard_page.dart';
import 'package:food_rescue_mobile/api/api_client.dart';
import 'package:food_rescue_mobile/models/request_browse.dart';
import 'package:food_rescue_mobile/models/reservation.dart';
import 'package:food_rescue_mobile/services/request_service.dart';
import 'package:food_rescue_mobile/services/reservation_service.dart';

class ProfileApi extends FoodRescueApi {
  ProfileApi() : super('http://localhost/api/v1/', null);
  Json? saved;
  final completion = Completer<Json>();
  @override
  Future<Json> updateProfile(Json data) {
    saved = data;
    return completion.future;
  }
}

class DashboardApi extends FoodRescueApi {
  int count = 3;
  DashboardApi() : super('http://localhost/api/v1/', null);
  @override
  Future<Json> listings(Json filters) async {
    expect(filters['scope'], 'mine');
    return {'count': count, 'results': <Json>[]};
  }
}

class DashboardRequests extends RequestService {
  DashboardRequests() : super(ApiClient());
  @override
  Future<RequestPage> listMine({
    int page = 1,
    String search = '',
    String area = '',
    RequestFilters filters = const RequestFilters(),
  }) async => const RequestPage(count: 2, results: []);
}

class DashboardReservations extends ReservationService {
  DashboardReservations() : super(ApiClient());
  @override
  Future<ReservationPage> list({
    String? role,
    String? status,
    String? sourceType,
    int? page,
    int? pageSize,
  }) async => const ReservationPage(count: 1, results: []);
}

void main() {
  test('WhatsApp local and international formats normalize consistently', () {
    expect(normalizeWhatsapp('0812 3456-7890'), '+6281234567890');
    expect(normalizeWhatsapp('+62 81234567890'), '+6281234567890');
    expect(normalizeWhatsapp('6281234567890'), '+6281234567890');
    expect(normalizeWhatsapp(''), isNull);
  });

  testWidgets('Dashboard shows API counts and switches to owned resources', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final api = DashboardApi();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: DashboardPage(
            user: {'id': 1, 'display_name': 'Fiqhi'},
            api: api,
            requests: DashboardRequests(),
            reservations: DashboardReservations(),
            onProfile: () {},
            children: const [
              Text('Reservasi milik saya'),
              Text('Request milik saya'),
              Text('Resource milik saya'),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Reservasi (1)'), findsOneWidget);
    expect(find.text('Request (2)'), findsOneWidget);
    expect(find.text('Resource (3)'), findsOneWidget);
    await tester.tap(find.text('Resource (3)'));
    await tester.pumpAndSettle();
    expect(find.text('Resource milik saya').hitTestable(), findsOneWidget);
    api.count = 4;
    ResourceUpdates.instance.didWrite('/listings/');
    await tester.pumpAndSettle();
    expect(find.text('Resource (4)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('profile sends normalized phone and blocks duplicate saves', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.runAsync(() async {
      for (final family in ['Nunito', 'Unbounded']) {
        final loader = FontLoader(family)
          ..addFont(rootBundle.load('assets/fonts/$family.ttf'));
        await loader.load();
      }
    });
    final api = ProfileApi();
    final boundary = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: RepaintBoundary(
          key: boundary,
          child: AccountPage(
            api: api,
            user: {
              'id': 1,
              'display_name': 'Fiqhi',
              'email': 'fiqhi@example.com',
            },
            onLogout: () async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      final image =
          await (boundary.currentContext!.findRenderObject()
                  as RenderRepaintBoundary)
              .toImage();
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('${Directory.systemTemp.path}/food-rescue-profile-fix.png')
          .writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nomor WhatsApp (opsional)'),
      '0812 3456 7890',
    );
    final save = find.widgetWithText(FilledButton, 'Simpan profil');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pump();
    expect(api.saved?['whatsapp_number'], '+6281234567890');
    expect(find.text('Menyimpan profil…'), findsOneWidget);
    expect(tester.takeException(), isNull);
    api.completion.complete({'id': 1, ...api.saved!});
    await tester.pumpAndSettle();
  });
}
