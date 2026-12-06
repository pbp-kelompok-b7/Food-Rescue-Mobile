/// A single field error from the backend failure envelope:
/// `{field, code, message}`.
class FieldError {
  const FieldError({this.field, required this.code, required this.message});

  final String? field;
  final String code;
  final String message;

  factory FieldError.fromJson(Map<String, dynamic> json) {
    return FieldError(
      field: json['field'] as String?,
      code: (json['code'] as String?) ?? 'error',
      message: (json['message'] as String?) ?? 'Terjadi kesalahan.',
    );
  }
}

/// Raised for any non-success response from the web service.
///
/// Wraps the backend failure envelope
/// `{success:false, message, errors:[{field, code, message}]}` and the HTTP
/// status, and exposes a localized, user-facing message via [displayMessage].
class ApiException implements Exception {
  ApiException({
    required this.statusCode,
    required this.message,
    this.errors = const [],
    this.isNetworkError = false,
  });

  final int statusCode;

  /// Top-level `message` from the envelope (or a fallback).
  final String message;

  /// Per-field errors from the envelope.
  final List<FieldError> errors;

  /// True when the request never reached the server (timeout, no connection).
  final bool isNetworkError;

  /// Primary machine-readable error code, if any.
  String? get primaryCode => errors.isNotEmpty ? errors.first.code : null;

  /// Error codes present in the response, for quick membership checks.
  Set<String> get codes => errors.map((e) => e.code).toSet();

  bool get isUnauthenticated =>
      statusCode == 401 || codes.contains('authentication_required');

  /// Maps the backend contract's error codes to Indonesian user-facing text.
  /// Falls back to the backend-provided message, then a generic message.
  String get displayMessage {
    if (isNetworkError) {
      return 'Tidak dapat terhubung ke server. Periksa koneksi dan konfigurasi API.';
    }
    const byCode = <String, String>{
      'authentication_required': 'Sesi berakhir. Silakan masuk kembali.',
      'permission_denied': 'Kamu tidak berhak melakukan aksi ini.',
      'csrf_failed': 'Verifikasi keamanan gagal. Muat ulang lalu coba lagi.',
      'stale_version':
          'Reservation sudah berubah. Muat ulang untuk melihat versi terbaru.',
      'insufficient_quantity':
          'Jumlah melebihi kuantitas yang tersedia.',
      'source_not_accepting':
          'Sumber (listing/request) sudah tidak menerima pengajuan.',
      'invalid_transition': 'Aksi ini tidak dapat dilakukan pada status saat ini.',
      'self_transaction': 'Kamu tidak dapat bertransaksi dengan dirimu sendiri.',
      'terms_mismatch': 'Syarat pengajuan tidak sesuai dengan sumbernya.',
      'deadline_passed': 'Batas waktu sumber sudah terlewat.',
      'page_not_found': 'Halaman data tidak ditemukan.',
      'not_found': 'Data tidak ditemukan.',
      'invalid_credentials': 'Email atau kata sandi salah.',
      'server_error': 'Terjadi kesalahan di server. Coba lagi nanti.',
    };
    final code = primaryCode;
    if (code != null && byCode.containsKey(code)) {
      return byCode[code]!;
    }
    if (errors.isNotEmpty && errors.first.message.isNotEmpty) {
      return errors.first.message;
    }
    return message.isNotEmpty ? message : 'Terjadi kesalahan ($statusCode).';
  }

  @override
  String toString() =>
      'ApiException($statusCode, code=$primaryCode, message=$message)';
}
