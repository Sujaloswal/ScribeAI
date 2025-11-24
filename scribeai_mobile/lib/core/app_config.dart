/// Global configuration shared across the Flutter client.
///
/// Values default to localhost endpoints so the mobile simulator can point to
/// the development Next.js + Socket.io stack. Override via build-time
/// `--dart-define` flags if you deploy elsewhere.
class AppConfig {
  AppConfig._();

  static const apiBaseUrl = String.fromEnvironment(
    'SCRIBE_API_BASE',
    defaultValue: 'http://10.122.35.209:4000',
  );

  static const socketUrl = String.fromEnvironment(
    'SCRIBE_SOCKET_URL',
    defaultValue: 'http://10.122.35.209:4000',
  );

  static const chunkDurationSeconds = 30;
}

