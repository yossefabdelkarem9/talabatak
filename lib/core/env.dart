/// Build-time settings, passed with `--dart-define`.
///
/// Default (no defines) = LOCAL: everything runs on the Firebase emulators on
/// your own computer. `--dart-define=FIREBASE_MODE=live` = the real project.
abstract final class AppEnv {
  static const _mode = String.fromEnvironment('FIREBASE_MODE', defaultValue: 'local');

  /// Anything other than an exact "live" stays local, so a typo can never
  /// reach real customers.
  static const isLocal = _mode != 'live';

  /// "demo-" projects can never talk to real Google servers.
  static const localProjectId = 'demo-talabatak';

  /// Optional fixed address of the local server, e.g. `192.168.1.10`.
  static const localHost = String.fromEnvironment('LOCAL_HOST');

  /// The number after `+` in pubspec.yaml (a test keeps them equal). The admin
  /// can require a newer one.
  static const buildNumber = 1;

  static const functionsRegion = 'europe-west1';

  /// Address of the live-location database of the real project. Empty = the
  /// one written in firebase_options.dart.
  static const liveDatabaseUrl = String.fromEnvironment('DATABASE_URL');

  static const mapTileUrl = String.fromEnvironment(
    'MAP_TILE_URL',
    defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
  );
}
