import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:flutter/foundation.dart';

import 'resource_updates.dart';

typedef Json = Map<String, dynamic>;

class ApiFailure implements Exception {
  const ApiFailure(this.message, {this.status, this.fields = const {}});

  final String message;
  final int? status;
  final Map<String, String> fields;
}

class FoodRescueApi {
  FoodRescueApi(String baseUrl, this.cookieJar, {Dio? client})
    : _client = client ?? Dio() {
    _client.options
      ..baseUrl = '${baseUrl.replaceFirst(RegExp(r'/+$'), '')}/'
      ..connectTimeout = const Duration(seconds: 10)
      ..receiveTimeout = const Duration(seconds: 15)
      ..headers = {'Accept': 'application/json'}
      ..followRedirects = false
      ..validateStatus = (_) => true;
    if (!kIsWeb && cookieJar != null) {
      _client.interceptors.add(CookieManager(cookieJar!));
    }
  }

  static const defaultBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: kIsWeb
        ? 'http://localhost:8017/api/v1/'
        : 'http://10.0.2.2:8000/api/v1/',
  );

  final Dio _client;
  final CookieJar? cookieJar;

  String get baseUrl => _client.options.baseUrl;

  Future<dynamic> _request(
    String path, {
    String method = 'GET',
    Json? body,
    Json? query,
    Map<String, String>? headers,
  }) async {
    final Response<dynamic> response;
    try {
      response = await _client.request<dynamic>(
        path,
        data: body,
        queryParameters: query,
        options: Options(
          method: method,
          headers: headers,
          extra: {if (kIsWeb) 'withCredentials': true},
        ),
      );
    } on DioException {
      throw const ApiFailure('Tidak dapat terhubung ke Food Rescue.');
    }
    final status = response.statusCode ?? 0;
    if (status == 204) {
      if (method != 'GET' && method != 'HEAD') {
        ResourceUpdates.instance.didWrite(path);
      }
      return null;
    }
    final envelope = response.data;
    if (envelope is Map<String, dynamic>) {
      if (status >= 200 && status < 300 && envelope['success'] == true) {
        if (method != 'GET' && method != 'HEAD') {
          ResourceUpdates.instance.didWrite(path);
        }
        return envelope['data'];
      }
      final fields = <String, String>{};
      for (final entry in (envelope['errors'] as List? ?? const [])) {
        if (entry is Map &&
            entry['field'] is String &&
            entry['message'] is String) {
          fields.putIfAbsent(
            entry['field'] as String,
            () => entry['message'] as String,
          );
        }
      }
      throw ApiFailure(
        envelope['message'] as String? ?? 'Permintaan gagal.',
        status: status,
        fields: fields,
      );
    }
    throw ApiFailure('Respons server tidak sesuai kontrak.', status: status);
  }

  Future<dynamic> _write(String path, String method, Json body) async {
    final csrf = await _request('auth/csrf/') as Json;
    return _request(
      path,
      method: method,
      body: body,
      headers: {
        if (!kIsWeb) 'Origin': Uri.parse(_client.options.baseUrl).origin,
        'X-CSRFToken': csrf['csrf_token'] as String,
      },
    );
  }

  Future<Json?> session() async {
    final data = await _request('auth/session/') as Json;
    return data['authenticated'] == true ? data['user'] as Json : null;
  }

  Future<Json> login(String email, String password) async => await _write(
    'auth/login/',
    'POST',
    {'email': email, 'password': password},
  ) as Json;

  Future<void> register(Json data) async =>
      _write('auth/register/', 'POST', data);

  Future<Json> loginWithGoogle(String credential) async {
    final data = await _write('auth/google/', 'POST', {
      'credential': credential,
    }) as Json;
    return data['user'] as Json;
  }

  Future<void> logout() async => _write('auth/logout/', 'POST', {});

  Future<Json> profile() async => await _request('users/me/') as Json;

  Future<Json> updateProfile(Json data) async =>
      await _write('users/me/', 'PATCH', data) as Json;

  Future<Json> listings(Json filters) async {
    final data = await _request('listings/', query: filters) as Json;
    for (final listing in (data['results'] as List).cast<Json>()) {
      _resolveListingPhoto(listing);
    }
    return data;
  }

  Future<Json> listing(String id) async {
    final data = await _request('listings/$id/') as Json;
    _resolveListingPhoto(data);
    return data;
  }

  void _resolveListingPhoto(Json listing) {
    final image = listing['image'];
    if (image is String && image.isNotEmpty) {
      final uri = Uri.tryParse(image);
      if (uri != null && !uri.hasScheme) {
        listing['image'] = Uri.parse(_client.options.baseUrl)
            .resolveUri(uri)
            .toString();
      }
    }
  }

  Future<Json> saveListing(Json data, {String? id}) async => await _write(
    id == null ? 'listings/' : 'listings/$id/',
    id == null ? 'POST' : 'PATCH',
    data,
  ) as Json;

  Future<void> closeListing(String id, String reason) async =>
      _write('listings/$id/close/', 'POST', {'reason': reason});

  Future<void> deleteListing(String id) async =>
      _write('listings/$id/', 'DELETE', {});

  Future<Json> referenceData() async =>
      await _request('reference-data/') as Json;

  Future<List<Json>> searchLocations(String query) async {
    final result = await _request(
      'locations/search/',
      query: {'q': query, 'limit': 5},
    ) as Json;
    return (result['results'] as List).cast<Json>();
  }
}
