import 'package:cookie_jar/cookie_jar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_rescue_mobile/data/food_rescue_api.dart';

void main() {
  const baseUrl = String.fromEnvironment('LOCAL_DJANGO_TEST_URL');
  test(
    'Django session and owner supply operations over HTTP',
    () async {
      final uri = Uri.parse(baseUrl);
      expect(
        uri.host,
        anyOf('localhost', '127.0.0.1', '10.0.2.2'),
        reason:
            'This test creates users and modifies data in a local database.',
      );
      final ownerApi = FoodRescueApi(baseUrl, CookieJar());
      final guestApi = FoodRescueApi(baseUrl, CookieJar());
      final otherApi = FoodRescueApi(baseUrl, CookieJar());
      final email =
          'mobile-${DateTime.now().microsecondsSinceEpoch}@example.com';
      const password = 'Flutter-Local-Supply#18';
      expect(await guestApi.session(), isNull);
      await ownerApi.register({
        'email': email,
        'password': password,
        'display_name': 'Flutter lokal',
      });
      final owner = await ownerApi.login(email, password);
      final otherEmail = 'other-$email';
      await otherApi.register({
        'email': otherEmail,
        'password': password,
        'display_name': 'Pengguna kedua',
      });
      await otherApi.login(otherEmail, password);
      expect((await ownerApi.session())?['id'], owner['id']);
      expect(
        (await ownerApi.updateProfile({
          'display_name': 'Flutter diuji',
        }))['display_name'],
        'Flutter diuji',
      );
      expect((await guestApi.referenceData())['categories'], isNotEmpty);

      final listing = await ownerApi.saveListing({
        'resource_type': 'PACKAGED_FOOD_SURPLUS',
        'title': 'Flutter local surplus',
        'category': 'prepared_meal',
        'description': 'Listing lokal untuk tes Flutter.',
        'quantity_total': '4',
        'unit': 'box',
        'mode': 'DONATE',
        'unit_price': '0.00',
        'condition': 'Belum dikonsumsi',
        'suitability': ['HUMAN_CONSUMPTION'],
        'location': {
          'label': 'Kampus UI',
          'area': 'Depok',
          'latitude': -6.36,
          'longitude': 106.83,
        },
        'available_until': DateTime.now()
            .toUtc()
            .add(const Duration(days: 1))
            .toIso8601String(),
      });
      final id = listing['id'].toString();
      expect((await guestApi.listing(id))['title'], 'Flutter local surplus');
      expect(
        (await guestApi.listings({'q': 'Flutter local surplus'}))['results'],
        isNotEmpty,
      );
      await expectLater(
        guestApi.saveListing({'title': 'Unauthorised'}, id: id),
        throwsA(isA<ApiFailure>()),
      );
      await expectLater(
        otherApi.saveListing({'title': 'Other owner'}, id: id),
        throwsA(
          isA<ApiFailure>().having((error) => error.status, 'status', 403),
        ),
      );
      final updated = await ownerApi.saveListing({
        'title': 'Flutter local updated',
        'mode': 'SELL',
        'unit_price': '12500.00',
      }, id: id);
      expect(updated['title'], 'Flutter local updated');
      expect((await guestApi.listing(id))['unit_price'], '12500.00');
      await ownerApi.closeListing(id, 'Selesai diuji');
      await expectLater(guestApi.listing(id), throwsA(isA<ApiFailure>()));
      await ownerApi.deleteListing(id);
      await ownerApi.logout();
      expect(await ownerApi.session(), isNull);
    },
    skip: baseUrl.isEmpty
        ? 'Set LOCAL_DJANGO_TEST_URL to an isolated local backend.'
        : false,
  );
}
