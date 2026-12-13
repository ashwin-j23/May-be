// Picks the Isar provider for the current platform. Import this file, never
// the _native or _web files directly, so the Isar schema stays out of web
// builds.
export 'isar_provider_web.dart'
    if (dart.library.io) 'isar_provider_native.dart';
