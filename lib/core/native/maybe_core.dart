import 'package:flutter/foundation.dart';
import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart'
    show ExternalLibrary;

import '../../shared/utils/logger.dart';
import '../../src/rust/api.dart' as rs;
import '../../src/rust/frb_generated.dart';

/// Loads the Rust core (`rust/`, crate `maybe_core`).
///
/// On Android, iOS, macOS, Windows and Linux the app logic (service
/// clients, metadata, mood, colours, stream choice) runs in Rust once
/// [init] has succeeded. The web build has no native library, so there the
/// Dart implementations stay in use; they are also the fallback if the
/// library ever fails to load.
class MaybeCore {
  MaybeCore._();

  static bool _loaded = false;
  static bool _ready = false;

  /// True once the native library is loaded and answering.
  static bool get isReady => _ready;

  /// Loads the library. Safe to call more than once. [externalLibrary] is
  /// for tests that load a host build of the crate.
  static Future<bool> init({ExternalLibrary? externalLibrary}) async {
    if (_ready) return true;
    if (kIsWeb) return false;
    try {
      await RustLib.init(externalLibrary: externalLibrary);
      final version = rs.coreVersion();
      _loaded = true;
      _ready = true;
      AppLogger.i('MaybeCore', 'Rust core $version loaded');
    } catch (e) {
      AppLogger.w('MaybeCore', 'Rust core unavailable, using Dart: $e');
    }
    return _ready;
  }

  /// Switches between the Rust and Dart paths once the library is loaded;
  /// for tests that compare the two.
  @visibleForTesting
  static void setEnabledForTesting(bool enabled) {
    _ready = enabled && _loaded;
  }
}
