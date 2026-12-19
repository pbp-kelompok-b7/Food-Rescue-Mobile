import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_rescue_mobile/data/food_rescue_api.dart';
import 'package:food_rescue_mobile/screens/supply_listing_page.dart';

class _SupplyApi extends FoodRescueApi {
  _SupplyApi() : super('http://example.invalid/api/v1/', null);

  String? closeReason;
  final locationQueries = <String>[];

  @override
  Future<Json> listing(String id) async => {
    'id': 1,
    'title': 'Paket nasi',
    'description': 'Paket nasi masak',
    'status': closeReason == null ? 'AVAILABLE' : 'CLOSED',
    'quantity_available': '1',
    'unit': 'box',
    'mode': 'DONATE',
    'owner': {'id': 1},
    'resource_type': 'PACKAGED_FOOD_SURPLUS',
  };

  @override
  Future<void> closeListing(String id, String reason) async {
    closeReason = reason;
  }

  @override
  Future<Json> referenceData() async => {
    'categories': [],
    'units': [],
    'suitabilities': [],
  };

  @override
  Future<List<Json>> searchLocations(String query) async {
    locationQueries.add(query);
    throw const ApiFailure('Pencarian lokasi sedang tidak tersedia.');
  }
}

void main() {
  testWidgets('closes a listing and refreshes its status', (tester) async {
    tester.view.physicalSize = const Size(390, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = _SupplyApi();
    await tester.pumpWidget(
      MaterialApp(
        home: SupplyDetailPage(
          id: '1',
          api: api,
          user: const {'id': 1},
          onLogin: () async => null,
          onClaim: (_) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tutup listing'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Tutup'));
    await tester.pumpAndSettle();
    expect(find.text('Alasan wajib diisi.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Stok habis');
    await tester.tap(find.widgetWithText(FilledButton, 'Tutup'));
    await tester.pumpAndSettle();

    expect(api.closeReason, 'Stok habis');
    expect(find.text('DITUTUP'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('uses manual coordinates when location search fails', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = _SupplyApi();
    await tester.pumpWidget(MaterialApp(home: SupplyEditor(api: api)));
    await tester.pumpAndSettle();
    final query = find.widgetWithText(TextField, 'Lokasi pickup');
    await tester.enterText(query, 'UI');
    await tester.tap(find.text('Cari'));
    await tester.pumpAndSettle();
    expect(api.locationQueries, isEmpty);
    expect(find.text('Masukkan 3\u2013200 karakter.'), findsOneWidget);

    await tester.enterText(query, 'Kampus UI');
    await tester.tap(find.text('Cari'));
    await tester.pumpAndSettle();
    expect(
      find.text('Pencarian lokasi sedang tidak tersedia.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Isi lokasi manual'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Area'), 'Depok');
    await tester.enterText(find.widgetWithText(TextField, 'Latitude'), '-6.36');
    await tester.enterText(
      find.widgetWithText(TextField, 'Longitude'),
      '106.83',
    );
    await tester.tap(find.text('Gunakan lokasi ini'));
    await tester.pumpAndSettle();

    expect(find.text('Lokasi terpilih: Kampus UI'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
