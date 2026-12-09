import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:flutter/foundation.dart';

import '../config/env.dart';
import '../data/resource_updates.dart';
import 'api_exception.dart';

/// Thin HTTP layer over the Django REST Framework web service.
///
/// Responsibilities:
/// - Prefix every request with [Env.apiBaseUrl].
/// - Persist and resend Django cookies via a [CookieJar] on native platforms,
///   and use the browser's cookie handling on web.
/// - Send `X-CSRFToken` on unsafe methods (the backend's `SessionAuthentication`
///   and `csrf_protect` views enforce CSRF on non-GET requests).
/// - Unwrap the success envelope `{success, message, data}` and translate any
///   failure envelope into an [ApiException].
///
/// This client is transport only; it holds no business logic.
class ApiClient {
  ApiClient({Dio? dio, CookieJar? cookieJar, String baseUrl = Env.apiBaseUrl})
    : _cookieJar = cookieJar ?? CookieJar(),
      _baseUrl = baseUrl.replaceFirst(RegExp(r'/+$'), ''),
      _dio = dio ?? Dio() {
    _dio.options
      ..baseUrl = _baseUrl
      ..connectTimeout = const Duration(seconds: 15)
      ..receiveTimeout = const Duration(seconds: 20)
      ..headers['Accept'] = 'application/json'
      // Treat every status as a normal response so this layer can convert
      // failures into ApiException itself instead of Dio throwing.
      ..validateStatus = (_) => true;
    if (kIsWeb) {
      // Browser-managed cookies are required for cross-origin session auth.
      _dio.options.extra['withCredentials'] = true;
    } else {
      _dio.interceptors.add(CookieManager(_cookieJar));
    }
  }

  final Dio _dio;
  final CookieJar _cookieJar;
  final String _baseUrl;
  String? _csrfTokenValue;

  CookieJar get cookieJar => _cookieJar;

  /// Current CSRF token from the bootstrap response or native cookie jar.
  Future<String?> _csrfToken() async {
    if (_csrfTokenValue != null) return _csrfTokenValue;

    final uri = Uri.parse(_baseUrl);
    final cookies = await _cookieJar.loadForRequest(uri);
    for (final c in cookies) {
      if (c.name == 'csrftoken') return c.value;
    }
    return null;
  }

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) {
    return _send('GET', path, query: query);
  }

  Future<dynamic> post(String path, {Object? body}) {
    return _send('POST', path, body: body);
  }

  Future<dynamic> patch(String path, {Object? body}) {
    return _send('PATCH', path, body: body);
  }

  Future<dynamic> delete(String path) {
    return _send('DELETE', path);
  }

  /// Seeds the Django CSRF cookie/token before an authenticated mutation.
  Future<void> bootstrapCsrf() async {
    await get('/auth/csrf/');
  }

  /// Performs the request and returns the unwrapped `data` payload on success.
  /// A 204 returns `null`. Any failure throws [ApiException].
  Future<dynamic> _send(
    String method,
    String path, {
    Map<String, dynamic>? query,
    Object? body,
  }) async {
    final headers = <String, dynamic>{};
    final isUnsafe = method != 'GET' && method != 'HEAD';
    if (isUnsafe) {
      final token = await _csrfToken();
      if (token != null) headers['X-CSRFToken'] = token;
      if (!kIsWeb) headers['Origin'] = Uri.parse(_baseUrl).origin;
      headers['Content-Type'] = 'application/json';
    }

    Response<dynamic> response;
    try {
      response = await _dio.request(
        path,
        data: body,
        queryParameters: query,
        options: Options(method: method, headers: headers),
      );
    } on DioException catch (e) {
      // No HTTP response: timeout, DNS, connection refused, etc.
      throw ApiException(
        statusCode: 0,
        message: e.message ?? 'Network error',
        isNetworkError: true,
      );
    }

    final status = response.statusCode ?? 0;
    final data = response.data;

    if (data is Map<String, dynamic> && data['data'] is Map<String, dynamic>) {
      final token = (data['data'] as Map<String, dynamic>)['csrf_token'];
      if (token is String) _csrfTokenValue = token;
    }

    if (status >= 200 && status < 300) {
      if (isUnsafe) ResourceUpdates.instance.didWrite(path);
      if (status == 204 || data == null) return null;
      if (data is Map<String, dynamic> && data['success'] == true) {
        return data['data'];
      }
      // Unexpected but successful shape; return as-is.
      return data;
    }

    // Failure: parse the contract envelope when available.
    throw _toException(status, data);
  }

  ApiException _toException(int status, dynamic data) {
    if (data is Map<String, dynamic>) {
      final rawErrors = data['errors'];
      final errors = <FieldError>[];
      if (rawErrors is List) {
        for (final e in rawErrors) {
          if (e is Map<String, dynamic>) errors.add(FieldError.fromJson(e));
        }
      }
      return ApiException(
        statusCode: status,
        message: (data['message'] as String?) ?? 'Request failed.',
        errors: errors,
      );
    }
    return ApiException(
      statusCode: status,
      message: 'Request failed ($status).',
    );
  }
}
