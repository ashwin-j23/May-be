# May~be — Cross-Platform Architecture

## 1. Target Platforms

| Platform | Status | Support Level |
|----------|--------|---------------|
| **Android** | ✅ Primary | Full feature parity |
| **iOS** | ✅ Supported | Full feature parity |
| **Web** | ⚠️ Partial | Streaming, search, library viewing; no offline downloads |
| **macOS** | ⚠️ Partial | Streaming, search, library viewing; desktop-optimized UI |
| **Windows** | ⚠️ Partial | Streaming, search, library viewing; desktop-optimized UI |
| **Linux** | ⚠️ Partial | Streaming, search, library viewing; desktop-optimized UI |

---

## 2. Cross-Platform Architecture Principles

### 2.1 Layered Platform Abstraction

```
┌─────────────────────────────────────────────────────────────┐
│                    UI Layer (Flutter Widgets)               │
│              Responsive: Mobile / Tablet / Desktop          │
├─────────────────────────────────────────────────────────────┤
│                  Business Logic Layer                       │
│          Platform-agnostic: Riverpod Providers              │
├─────────────────────────────────────────────────────────────┤
│                  Platform Adapter Layer                     │
│  Spotify | YouTubeMusic | AppleMusic | JioSaavn             │
│  Each adapter detects platform and adjusts behavior         │
├─────────────────────────────────────────────────────────────┤
│                  Service Layer                              │
│  Auth | Audio | Storage | Network | Analytics               │
│  Each service has platform-specific implementations        │
├─────────────────────────────────────────────────────────────┤
│                  Native Platform Layer                      │
│  Android | iOS | Web | macOS | Windows | Linux              │
│  Platform channels, native plugins, OS APIs                 │
└─────────────────────────────────────────────────────────────┘
```

### 2.2 Conditional Implementation Pattern

```dart
// lib/core/services/platform_service.dart
abstract class PlatformService {
  Future<void> initialize();
}

class MobilePlatformService implements PlatformService {
  @override
  Future<void> initialize() async {
    // Mobile-specific: notifications, biometrics, background tasks
  }
}

class WebPlatformService implements PlatformService {
  @override
  Future<void> initialize() async {
    // Web-specific: browser notifications, IndexedDB storage
  }
}

class DesktopPlatformService implements PlatformService {
  @override
  Future<void> initialize() async {
    // Desktop-specific: system tray, window management
  }
}

// Factory
PlatformService getPlatformService() {
  if (kIsWeb) return WebPlatformService();
  if (Platform.isAndroid || Platform.isIOS) return MobilePlatformService();
  return DesktopPlatformService();
}
```

### 2.3 Responsive UI Strategy

```dart
// lib/shared/widgets/responsive_scaffold.dart
class ResponsiveScaffold extends StatelessWidget {
  final Widget body;
  final Widget? bottomNavigation;
  final Widget? sideRail;

  const ResponsiveScaffold({this.body, this.bottomNavigation, this.sideRail});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    
    if (width >= 840) {
      // Desktop: side rail + content
      return Row(children: [sideRail!, Expanded(child: body)]);
    } else if (width >= 600) {
      // Tablet: bottom nav + content
      return Column(children: [Expanded(child: body), bottomNavigation!]);
    } else {
      // Mobile: bottom nav + content
      return Scaffold(body: body, bottomNavigationBar: bottomNavigation);
    }
  }
}
```

---

## 3. Platform-Specific Configuration

### 3.1 Redirect URI Strategy

```dart
// lib/shared/constants/platforms.dart
abstract class PlatformAdaptive {
  static String get redirectScheme => 'maybe';
  
  static String get mobileRedirectUri => 'maybe://callback';
  static String get webRedirectUri => 'https://maybe.app/callback';
  
  static String get redirectUri {
    if (kIsWeb) return webRedirectUri;
    return mobileRedirectUri;
  }
  
  static String get userAgent {
    if (kIsWeb) {
      return 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36';
    } else if (Platform.isAndroid) {
      return 'Mozilla/5.0 (Linux; Android 10; SM-G973F) AppleWebKit/537.36';
    } else if (Platform.isIOS) {
      return 'Mozilla/5.0 (iPhone; CPU iPhone OS 14_0 like Mac OS X) AppleWebKit/605.1.15';
    } else if (Platform.isMacOS) {
      return 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36';
    } else if (Platform.isWindows) {
      return 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36';
    } else if (Platform.isLinux) {
      return 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36';
    }
    return 'Mozilla/5.0';
  }
}
```

### 3.2 Storage Strategy

```dart
// lib/core/storage/platform_storage.dart
abstract class PlatformStorage {
  Future<void> initialize();
  Future<String> getDownloadDirectory();
  Future<void> saveFile(String path, List<int> bytes);
  Future<List<int>?> readFile(String path);
  Future<void> deleteFile(String path);
}

class MobileStorage implements PlatformStorage {
  @override
  Future<String> getDownloadDirectory() async {
    final dir = await getApplicationDocumentsDirectory();
    return '${dir.path}/downloads';
  }
}

class WebStorage implements PlatformStorage {
  @override
  Future<String> getDownloadDirectory() async {
    // Web uses IndexedDB or browser download API
    return 'downloads';
  }
}

class DesktopStorage implements PlatformStorage {
  @override
  Future<String> getDownloadDirectory() async {
    final dir = await getApplicationDocumentsDirectory();
    return '${dir.path}/downloads';
  }
}
```

### 3.3 Auth Strategy

```dart
// lib/core/auth/platform_auth.dart
abstract class PlatformAuth {
  Future<AuthResult> authenticate();
}

class MobileAuth implements PlatformAuth {
  @override
  Future<AuthResult> authenticate() async {
    // Use flutter_appauth for native OAuth
  }
}

class WebAuth implements PlatformAuth {
  @override
  Future<AuthResult> authenticate() async {
    // Use url_launcher + redirect URI for web OAuth
    // Or use Firebase Auth for web
  }
}

class DesktopAuth implements PlatformAuth {
  @override
  Future<AuthResult> authenticate() async {
    // Use system browser + redirect URI
    // Or use device code flow
  }
}
```

---

## 4. Plugin Compatibility Matrix

| Plugin | Android | iOS | Web | macOS | Windows | Linux | Action Required |
|--------|---------|-----|-----|-------|---------|-------|-----------------|
| `just_audio` | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | None |
| `audio_service` | ✅ | ✅ | ⚠️ | ⚠️ | ⚠️ | ⚠️ | Test desktop/web |
| `flutter_secure_storage` | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | None |
| `flutter_appauth` | ✅ | ✅ | ❌ | ❌ | ❌ | ❌ | Replace with web-compatible OAuth |
| `local_auth` | ✅ | ✅ | ❌ | ❌ | ❌ | ❌ | Guard with platform check |
| `google_sign_in` | ✅ | ❌ | ⚠️ | ❌ | ❌ | ❌ | Evaluate alternatives |
| `sign_in_with_apple` | ❌ | ✅ | ❌ | ✅ | ❌ | ❌ | Guard with platform check |
| `firebase_core` | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | None |
| `firebase_auth` | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | None |
| `firebase_crashlytics` | ✅ | ✅ | ❌ | ❌ | ❌ | ❌ | Guard with `!kIsWeb` |
| `firebase_analytics` | ✅ | ✅ | ✅ | ⚠️ | ⚠️ | ⚠️ | Verify desktop support |
| `firebase_app_distribution` | ✅ | ✅ | ❌ | ❌ | ❌ | ❌ | Remove or guard |
| `package_info_plus` | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | None |
| `isar` | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | None |
| `path_provider` | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | None |
| `dio` | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | None |
| `cached_network_image` | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | None |
| `url_launcher` | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | None |
| `permission_handler` | ✅ | ✅ | ⚠️ | ⚠️ | ⚠️ | ⚠️ | Guard web/desktop |
| `webview_flutter` | ✅ | ✅ | ✅ | ❌ | ✅ | ⚠️ | Test desktop support |
| `workmanager` | ✅ | ✅ | ❌ | ❌ | ❌ | ❌ | Guard with platform check |
| `flutter_background_service` | ✅ | ✅ | ❌ | ❌ | ❌ | ❌ | Guard with platform check |

---

## 5. Critical Fixes Required

### 5.1 Fix `download_manager.dart` for Web Compatibility

**Current Issue:** Imports `dart:io` which breaks web compilation.

**Solution:** Use conditional imports.

```dart
// lib/core/storage/download_manager.dart
export 'download_manager_mobile.dart'
    if (dart.library.html) 'download_manager_web.dart'
    if (dart.library.io) 'download_manager_desktop.dart';
```

### 5.2 Fix Firebase Crashlytics for Web/Desktop

**Current Issue:** `FirebaseCrashlytics` crashes on web/desktop.

**Solution:** Wrap in platform guard.

```dart
// lib/main.dart
if (!kIsWeb) {
  FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterError;
  PlatformDispatcher.instance.onError = (error, stack) {
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    return true;
  };
}
```

### 5.3 Fix OAuth Redirect URIs

**Current Issue:** `maybe://` scheme doesn't work on web.

**Solution:** Platform-adaptive redirect URIs.

```dart
// lib/shared/constants/platforms.dart
static String get redirectUri {
  if (kIsWeb) return 'https://maybe.app/callback';
  return 'maybe://callback';
}
```

### 5.4 Fix Hardcoded User-Agent

**Current Issue:** Android-only User-Agent in YouTube Music adapter.

**Solution:** Platform-adaptive User-Agent.

```dart
// lib/core/platform/youtube_music_adapter.dart
String get userAgent {
  if (kIsWeb) {
    return 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36';
  } else if (Platform.isAndroid) {
    return 'Mozilla/5.0 (Linux; Android 10; SM-G973F) AppleWebKit/537.36';
  } else if (Platform.isIOS) {
    return 'Mozilla/5.0 (iPhone; CPU iPhone OS 14_0 like Mac OS X) AppleWebKit/605.1.15';
  }
  return 'Mozilla/5.0';
}
```

### 5.5 Fix Hardcoded App-Platform Header

**Current Issue:** Hardcoded `App-Platform: iOS` in Spotify adapter.

**Solution:** Platform-adaptive header.

```dart
// lib/core/platform/spotify_adapter.dart
String get platformHeader {
  if (Platform.isIOS) return 'iOS';
  if (Platform.isAndroid) return 'Android';
  if (Platform.isMacOS) return 'macOS';
  if (Platform.isWindows) return 'Windows';
  if (Platform.isLinux) return 'Linux';
  return 'Web';
}
```

---

## 6. Web-Specific Considerations

### 6.1 Limitations

| Feature | Web Support | Notes |
|---------|-------------|-------|
| Streaming | ✅ | Via HTTPS URLs |
| Search | ✅ | Full API support |
| Library viewing | ✅ | Read-only access |
| Playlists | ✅ | View and create |
| Offline downloads | ❌ | No file system access |
| Background playback | ❌ | Browser limitations |
| Push notifications | ⚠️ | Requires service worker |
| Biometric auth | ❌ | Use password fallback |
| Apple Music auth | ⚠️ | Requires MusicKit JS |
| YouTube Music auth | ⚠️ | Requires Google Sign-In web |

### 6.2 Web Storage Strategy

```dart
// Web uses IndexedDB via Isar or localStorage
class WebStorage implements PlatformStorage {
  @override
  Future<void> saveFile(String path, List<int> bytes) async {
    // Use IndexedDB or download as blob
  }
}
```

---

## 7. Desktop-Specific Considerations

### 7.1 Limitations

| Feature | Desktop Support | Notes |
|---------|-----------------|-------|
| Streaming | ✅ | Full support |
| Search | ✅ | Full API support |
| Library viewing | ✅ | Full support |
| Offline downloads | ✅ | File system access |
| Background playback | ⚠️ | Minimized window only |
| System media keys | ✅ | Via audio_service |
| Window management | ✅ | Platform-specific APIs |
| Menu bar | ⚠️ | Platform-specific |

### 7.2 Desktop UI Adaptations

```dart
// Desktop layout
class DesktopLayout extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // Side navigation rail
        NavigationRail(
          selectedIndex: _selectedIndex,
          destinations: [
            NavigationRailDestination(icon: Icon(Icons.home), label: Text('Home')),
            NavigationRailDestination(icon: Icon(Icons.library_music), label: Text('Library')),
            NavigationRailDestination(icon: Icon(Icons.search), label: Text('Search')),
            NavigationRailDestination(icon: Icon(Icons.settings), label: Text('Settings')),
          ],
        ),
        // Main content
        Expanded(child: _buildContent()),
        // Now playing sidebar
        if (_isPlaying) NowPlayingSidebar(),
      ],
    );
  }
}
```

---

## 8. Implementation Plan

### Phase 1: Critical Fixes (Week 1)

| Task | File | Priority |
|------|------|----------|
| Fix `download_manager.dart` for web | `lib/core/storage/` | P0 |
| Guard Firebase Crashlytics | `lib/main.dart` | P0 |
| Fix OAuth redirect URIs | `lib/shared/constants/platforms.dart` | P0 |
| Fix User-Agent | `lib/core/platform/youtube_music_adapter.dart` | P0 |
| Fix App-Platform header | `lib/core/platform/spotify_adapter.dart` | P0 |

### Phase 2: Platform Services (Week 2-3)

| Task | File | Priority |
|------|------|----------|
| Create platform storage abstraction | `lib/core/storage/` | P1 |
| Create platform auth abstraction | `lib/core/auth/` | P1 |
| Create platform audio abstraction | `lib/core/audio/` | P1 |
| Implement web OAuth flows | `lib/core/auth/` | P1 |

### Phase 3: Desktop/Web UI (Week 4-5)

| Task | File | Priority |
|------|------|----------|
| Responsive scaffold | `lib/shared/widgets/` | P1 |
| Desktop layout (side rail) | `lib/shared/widgets/` | P2 |
| Web-specific auth flows | `lib/features/settings/` | P2 |
| Desktop window management | `windows/`, `macos/` | P2 |

### Phase 4: Testing (Week 6)

| Task | Platform | Priority |
|------|----------|----------|
| Test Android build | Android | P1 |
| Test iOS build | iOS | P1 |
| Test web build | Web | P1 |
| Test macOS build | macOS | P2 |
| Test Windows build | Windows | P2 |
| Test Linux build | Linux | P2 |

---

## 9. File Structure (Cross-Platform)

```
lib/
├── core/
│   ├── auth/
│   │   ├── spotify_auth.dart          # Platform-adaptive
│   │   ├── youtube_music_auth.dart    # Platform-adaptive
│   │   ├── apple_music_auth.dart      # Platform-adaptive
│   │   ├── biometric_auth.dart        # Platform-guarded
│   │   └── token_vault.dart           # Cross-platform
│   ├── platform/
│   │   ├── platform_adapter.dart      # Cross-platform interface
│   │   ├── spotify_adapter.dart       # Platform-adaptive headers
│   │   ├── youtube_music_adapter.dart # Platform-adaptive User-Agent
│   │   └── apple_music_adapter.dart   # Platform-adaptive
│   ├── storage/
│   │   ├── platform_storage.dart      # NEW: Abstract interface
│   │   ├── download_manager.dart      # NEW: Conditional exports
│   │   ├── download_manager_mobile.dart
│   │   ├── download_manager_web.dart
│   │   ├── download_manager_desktop.dart
│   │   └── isar_provider.dart         # Guarded for web
│   ├── audio/
│   │   ├── audio_service_init.dart    # Platform-guarded
│   │   ├── audio_handler.dart         # Cross-platform
│   │   └── web_audio_engine.dart      # Web-specific
│   └── theme/
│       └── adaptive_theme_provider.dart # Cross-platform
├── features/
│   └── settings/
│       ├── settings_screen.dart       # Responsive
│       ├── connected_services_screen.dart # Cross-platform
│       └── apple_music_auth_screen.dart   # Platform-adaptive
└── main.dart                          # Platform-guarded Firebase
```

---

## 10. Build Configuration

### 10.1 Flutter Build Commands

```bash
# Android
flutter build apk --release
flutter build appbundle --release

# iOS
flutter build ios --release

# Web
flutter build web --release --web-renderer html

# macOS
flutter build macos --release

# Windows
flutter build windows --release

# Linux
flutter build linux --release

# All platforms
flutter build apk --release && \
flutter build web --release && \
flutter build macos --release && \
flutter build windows --release && \
flutter build linux --release
```

### 10.2 Platform-Specific Flavors

```yaml
# pubspec.yaml doesn't change, but build flavors can:
flutter build apk --flavor development --target lib/main_development.dart
flutter build apk --flavor production --target lib/main_production.dart
```

---

## 11. CI/CD for Multi-Platform

```yaml
# .github/workflows/build.yml
name: Multi-Platform Build

on: [push, pull_request]

jobs:
  build-android:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: subosito/flutter-action@v2
      - run: flutter pub get
      - run: flutter analyze
      - run: flutter build apk --release
      - uses: actions/upload-artifact@v4
        with:
          name: android-apk
          path: build/app/outputs/flutter-apk/app-release.apk

  build-ios:
    runs-on: macos-latest
    steps:
      - uses: actions/checkout@v4
      - uses: subosito/flutter-action@v2
      - run: flutter pub get
      - run: flutter analyze
      - run: flutter build ios --release
      - uses: actions/upload-artifact@v4
        with:
          name: ios-ipa
          path: build/ios/ipa/*.ipa

  build-web:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: subosito/flutter-action@v2
      - run: flutter pub get
      - run: flutter analyze
      - run: flutter build web --release
      - uses: actions/upload-artifact@v4
        with:
          name: web-build
          path: build/web/

  build-desktop:
    runs-on: ${{ matrix.os }}
    strategy:
      matrix:
        os: [macos-latest, windows-latest, ubuntu-latest]
    steps:
      - uses: actions/checkout@v4
      - uses: subosito/flutter-action@v2
      - run: flutter pub get
      - run: flutter analyze
      - run: flutter build ${{ runner.os == 'macos-latest' && 'macos' || runner.os == 'windows-latest' && 'windows' || 'linux' }} --release
      - uses: actions/upload-artifact@v4
        with:
          name: ${{ runner.os }}-build
          path: build/${{ runner.os == 'macos-latest' && 'macos' || runner.os == 'windows-latest' && 'windows' || 'linux' }}/release/
```

---

## 12. Testing Strategy

| Test Type | Tools | Platforms |
|-----------|-------|-----------|
| Unit tests | `flutter test` | All |
| Widget tests | `flutter test` | All |
| Integration tests | `flutter test integration_test/` | All |
| Firebase Test Lab | Android/iOS devices | Android, iOS |
| Manual testing | Physical devices + simulators | All |
| Web testing | Chrome, Firefox, Safari | Web |
| Desktop testing | Native OS | macOS, Windows, Linux |

---

## 13. Documentation Updates

### 13.1 README.md

Add cross-platform badges and build instructions:

```markdown
## Supported Platforms

| Platform | Status |
|----------|--------|
| Android | ✅ Full support |
| iOS | ✅ Full support |
| Web | ⚠️ Partial (streaming, search, library) |
| macOS | ⚠️ Partial (streaming, search, library) |
| Windows | ⚠️ Partial (streaming, search, library) |
| Linux | ⚠️ Partial (streaming, search, library) |

## Building

```bash
# Android
flutter build apk --release

# iOS
flutter build ios --release

# Web
flutter build web --release

# Desktop
flutter build macos --release
flutter build windows --release
flutter build linux --release
```
```

### 13.2 TECHNICAL_IMPLEMENTATION.md

Add cross-platform section covering:
- Platform abstraction layers
- Conditional compilation patterns
- Plugin compatibility matrix
- Responsive UI strategy

---

## 14. Success Criteria

- [ ] `flutter analyze` passes on all platforms
- [ ] `flutter build` succeeds for Android, iOS, Web, macOS, Windows, Linux
- [ ] No `dart:io` imports in web-compiled code
- [ ] All OAuth flows work on mobile and web
- [ ] Audio playback works on all platforms
- [ ] UI adapts responsively from mobile (320dp) to desktop (2560dp)
- [ ] No platform-specific crashes on any target platform
- [ ] CI/CD builds all 6 platforms successfully
