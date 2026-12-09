import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_rescue_mobile/api/api_client.dart';
import 'package:food_rescue_mobile/api/api_exception.dart';
import 'package:food_rescue_mobile/data/food_rescue_api.dart';
import 'package:food_rescue_mobile/data/resource_updates.dart';

Dio _transport() => Dio()
  ..interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        final failed = options.path.contains('fail');
        handler.resolve(
          Response(
            requestOptions: options,
            statusCode: failed
                ? 400
                : options.method == 'DELETE'
                ? 204
                : 200,
            data: {
              'success': !failed,
              'message': 'Result',
              'data': {'csrf_token': 'test'},
            },
          ),
        );
      },
    ),
  );

void main() {
  test(
    'both API clients invalidate resource views only after successful writes',
    () async {
      var changes = 0;
      void listener() => changes++;
      ResourceUpdates.instance.addListener(listener);
      addTearDown(() => ResourceUpdates.instance.removeListener(listener));
      final client = ApiClient(
        dio: _transport(),
        baseUrl: 'https://example.test/api/v1',
      );
      await client.get('/requests/');
      await client.post('/auth/login/');
      expect(changes, 0);
      await expectLater(
        client.post('/reservations/fail/'),
        throwsA(isA<ApiException>()),
      );
      expect(changes, 0);
      await client.post('/reservations/1/accept/');
      expect(changes, 1);
      final foundation = FoodRescueApi(
        'https://example.test/api/v1/',
        null,
        client: _transport(),
      );
      await foundation.saveListing({'name': 'Updated'}, id: '1');
      expect(changes, 2);
      await foundation.deleteListing('1');
      expect(changes, 3);
    },
  );
}
