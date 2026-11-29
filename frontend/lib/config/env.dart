/// Build-time configuration.
///
/// Override when running, e.g.:
///   flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8000
/// The default works with `adb reverse tcp:8000 tcp:8000` over USB.
class Env {
  const Env._();

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:8000',
  );
}
