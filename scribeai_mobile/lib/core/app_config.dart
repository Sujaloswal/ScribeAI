/// Global configuration shared across the Flutter client.
///
/// Values default to localhost endpoints so the mobile simulator can point to
/// the development Next.js + Socket.io stack. Override via build-time
/// `--dart-define` flags if you deploy elsewhere.
class AppConfig {
  AppConfig._();

  static const apiBaseUrl = String.fromEnvironment(
    'SCRIBE_API_BASE',
    defaultValue: 'https://note-pilotai.vercel.app',
  );

  static const deepgramApiKey = String.fromEnvironment(
    'DEEPGRAM_API_KEY',
    defaultValue: '9c4d560d1d40a5872b891e061e9a3d13ddd807bc',
  );

  static const chunkDurationSeconds = 30;
}

