/// Compile-time configuration read from `--dart-define`.
///
/// Example:
/// ```sh
/// flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
/// ```
class Env {
  const Env._();

  /// Base URL of the Django REST Framework web service, including the
  /// `/api/v1` prefix and no trailing slash.
  ///
  /// Default targets the Android emulator, which maps `10.0.2.2` to the host
  /// machine's `localhost` where the Django dev server runs on port 8000.
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000/api/v1',
  );
}
