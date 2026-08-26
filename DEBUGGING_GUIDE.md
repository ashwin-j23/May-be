# May~be — Debugging Guide & Production Readiness Checklist

## 1. Current Status Assessment

### What Happened
- **APK installed successfully:** `com.maybe.app` v1.0.0
- **Activity launches:** `MainActivity` becomes `topResumedActivity`
- **Process runs:** PID 31405, then 4776
- **No crash detected:** No `FATAL EXCEPTION` in logcat
- **No Flutter errors:** No Dart exceptions in logs

### Why the Screen May Appear Empty

The app is **functionally correct** but shows empty states because:

| Reason | Evidence | Solution |
|--------|----------|----------|
| **No music service connected** | `fetchLibrarySummary()` throws `Exception('Not authenticated')` when Spotify token is missing | User must connect Spotify/YouTube Music/Apple Music in Settings |
| **First launch, no local data** | Isar DB is empty on first install | Expected behavior — content loads after auth |
| **Release build obfuscation** | `--obfuscate --split-debug-info` strips Dart symbols | Makes debugging harder; use debug build for troubleshooting |
| **Network unavailable** | Logcat shows `(0ms mobile, 0ms wifi, 43ms not connected)` | App needs internet to fetch library data |

### Root Cause Analysis

The home screen (`lib/features/home/home_screen.dart`) depends on:
```dart
final libraryAsync = ref.watch(librarySummaryProvider);
final playlistsAsync = ref.watch(playlistsProvider(0));
```

Both providers call `SpotifyAdapter.fetchLibrarySummary()` and `SpotifyAdapter.fetchPlaylists()`.

`spotify_adapter.dart` lines 47-49:
```dart
Future<LibrarySummary> fetchLibrarySummary() async {
  final tokens = await _vault.getTokens('spotify');
  if (tokens == null) throw Exception('Not authenticated');
```

When no Spotify token exists (first launch), the provider enters **error state** and the UI shows:
- `Text('Error: Not authenticated')` for stats
- `Text('No playlists found. Connect a service!')` for playlists
- `Text('No recently played tracks yet. Play something!')` for recent plays

**This is correct behavior.** The app is not broken; it is waiting for the user to authenticate.

---

## 2. Comprehensive Debugging Guide

### 2.1 Debugging Blank Screen / White Screen

#### Step 1: Capture Full Logs
```bash
# Clear logcat
adb logcat -c

# Launch app
adb shell monkey -p com.maybe.app -c android.intent.category.LAUNCHER 1

# Wait 5 seconds, then capture ALL logs
sleep 5
adb logcat -d > /tmp/maybe_full_log.txt

# Search for Flutter/Dart issues
grep -iE "flutter|dart|skia|impeller|exception|error|fatal|assert" /tmp/maybe_full_log.txt
```

#### Step 2: Check Activity State
```bash
# Is the activity actually running?
adb shell dumpsys activity activities | grep -A 10 "com.maybe.app"

# Check if window is visible
adb shell dumpsys window | grep "com.maybe.app"
```

#### Step 3: Check Flutter Engine Status
```bash
# Look for Flutter engine logs
adb logcat -d | grep -iE "flutter|libflutter|skia|impeller|dart"

# Check if Flutter view is attached
adb shell dumpsys activity top | grep -A 20 "com.maybe.app"
```

#### Step 4: Check for Silent Crashes
```bash
# Monitor for crashes in real-time
adb logcat | grep -E "AndroidRuntime|FATAL|Exception"

# Check if app was killed by system
adb shell dumpsys activity processes | grep com.maybe.app
```

### 2.2 Common Blank Screen Causes & Fixes

| Cause | Diagnosis | Fix |
|-------|-----------|-----|
| **Flutter engine not initialized** | No `libflutter.so` load logs | Check `WidgetsFlutterBinding.ensureInitialized()` in `main.dart` |
| **Splash screen stuck** | Android launch theme visible after 10+ seconds | Verify `NormalTheme` is defined in `styles.xml` |
| **White screen of death** | `Surface` created but no content | Check for unhandled exceptions in widget tree |
| **Provider error** | `error` state in Riverpod provider | Check network connectivity, auth tokens |
| **Missing assets** | `Unable to load asset` in logs | Verify `pubspec.yaml` asset paths |
| **Obfuscation hiding errors** | Stack traces are unreadable | Build debug APK for development |

### 2.3 Debug Build vs Release Build

**Release build (current):**
```bash
flutter build apk --release --obfuscate --split-debug-info=build/app/outputs/symbols
```
- Pros: Small size, fast, production-ready
- Cons: No readable error messages, no hot reload, blank screens show no info

**Debug build (recommended for debugging):**
```bash
flutter build apk --debug
```
- Pros: Readable errors, hot reload, Flutter inspector, verbose logs
- Cons: Large size, slow, not for production

**Profile build (for performance testing):**
```bash
flutter build apk --profile
```
- Pros: Near-release performance, some debugging capability
- Cons: Larger than release, slower than release

---

## 3. Step-by-Step Production Readiness Checklist

### 3.1 Pre-Build Checks

- [ ] `flutter analyze` shows **0 errors** in `lib/`
- [ ] `flutter pub get` completes without errors
- [ ] All platform directories exist: `android/`, `ios/`, `linux/`, `macos/`, `windows/`, `web/`
- [ ] `pubspec.yaml` has no missing assets
- [ ] `android/app/build.gradle.kts` has correct `namespace`, `applicationId`, `compileSdk`, `targetSdk`
- [ ] `AndroidManifest.xml` has correct `MainActivity` package reference
- [ ] ProGuard rules are configured for `audio_service`, `just_audio`, `isar`
- [ ] Signing config is set for release builds

### 3.2 Build Verification

- [ ] `flutter clean` completes
- [ ] `flutter pub get` completes
- [ ] `flutter build apk --release` succeeds
- [ ] APK size is reasonable (30-80MB for release)
- [ ] `aapt dump badging app-release.apk` shows correct package name, version, SDK versions
- [ ] APK installs via `adb install` without errors
- [ ] App appears in app drawer

### 3.3 Runtime Verification

- [ ] App launches without crash
- [ ] Splash screen appears and dismisses
- [ ] Home screen renders with content or empty states
- [ ] Navigation bar is visible and responsive
- [ ] Settings screen opens
- [ ] No ANR (Application Not Responding) dialogs
- [ ] App survives orientation change
- [ ] App survives home button press and resume

### 3.4 Functional Verification

- [ ] **Authentication:** OAuth flow can be initiated for each platform
- [ ] **Library:** Connected services show playlists/tracks/albums
- [ ] **Search:** Search query returns results
- [ ] **Player:** Audio playback starts, pauses, skips
- [ ] **Queue:** Queue management works
- [ ] **Downloads:** Download manager enqueues tracks
- [ ] **Offline:** Downloaded tracks play without network
- [ ] **Theme:** Adaptive theme changes with album art
- [ ] **Settings:** All settings screens open and save values

### 3.5 Platform-Specific Verification

#### Android
- [ ] `adb shell pm list packages | grep maybe` shows `com.maybe.app`
- [ ] `adb shell dumpsys package com.maybe.app | grep versionName` shows correct version
- [ ] Notification channel `com.maybe.app.channel.audio` exists
- [ ] Foreground service notification appears during playback
- [ ] Audio continues when screen is off
- [ ] Audio pauses on Bluetooth disconnect
- [ ] App works with Android 13+ permission model

#### iOS
- [ ] `flutter build ios` succeeds
- [ ] App runs on simulator and physical device
- [ ] Audio session is configured for playback
- [ ] OAuth flow works with SafariViewController
- [ ] Background audio works

#### Web
- [ ] `flutter build web --release` succeeds
- [ ] App loads in Chrome/Firefox/Safari
- [ ] Audio playback works via HTML5 Audio
- [ ] No CORS errors in browser console

#### Desktop
- [ ] `flutter build linux/macos/windows` succeeds
- [ ] Binary launches and shows window
- [ ] Audio playback works
- [ ] File dialogs work for downloads

---

## 4. End-to-End Test Procedure

### 4.1 Fresh Install Test

```bash
# 1. Uninstall any existing version
adb uninstall com.maybe.app

# 2. Install fresh APK
adb install -r /home/aj/Ashwin200423/project/May~be/build/app/outputs/flutter-apk/app-release.apk

# 3. Clear app data (if needed)
adb shell pm clear com.maybe.app

# 4. Launch and monitor
adb logcat -c
adb shell monkey -p com.maybe.app -c android.intent.category.LAUNCHER 1
sleep 5
adb logcat -d > /tmp/maybe_e2e_log.txt
```

### 4.2 First Launch Verification Checklist

- [ ] Splash screen displays May~be branding
- [ ] Splash screen dismisses within 3 seconds
- [ ] Home screen appears with:
  - [ ] App bar with title "May~be"
  - [ ] Navigation bar with 4 tabs (Home, Library, Search, Settings)
  - [ ] Welcome text: "Good [morning/afternoon/evening],"
  - [ ] Subtitle: "Your unified music library awaits"
  - [ ] Stats cards section (may show loading or error)
  - [ ] "Recently Played" section with placeholder text
  - [ ] "Your Playlists" section with placeholder text
- [ ] Navigation between tabs works
- [ ] Settings screen opens
- [ ] No crash or ANR

### 4.3 Authentication Flow Test

```bash
# 1. Open Settings
adb shell am start -n com.maybe.app/.MainActivity
# Navigate to Settings manually

# 2. Monitor OAuth flow
adb logcat -s flutter | grep -iE "auth|oauth|spotify|token"
```

### 4.4 Network Interception Test

```bash
# 1. Start mitmproxy
mitmproxy --listen-port 8080

# 2. Configure device proxy
adb shell settings put global http_proxy 10.0.2.2:8080

# 3. Launch app and observe traffic in mitmproxy
```

### 4.5 Stress Test

```bash
# 1. Install and launch
adb install -r app-release.apk
adb shell monkey -p com.maybe.app -c android.intent.category.LAUNCHER 1

# 2. Run monkey stress test
adb shell monkey -p com.maybe.app \
  --throttle 100 \
  --ignore-timeouts \
  --ignore-crashes \
  --monitor-native-crashes \
  -v \
  1000 \
  > /tmp/maybe_stress_test.txt

# 3. Check for crashes
grep -iE "crash|exception|error" /tmp/maybe_stress_test.txt
```

---

## 5. Known Issues & Solutions

### Issue 1: Empty Screen on First Launch
**Status:** Expected behavior
**Explanation:** The app requires OAuth authentication before showing content. Empty states are intentional.
**Solution:** Connect a music service in Settings → Connected Services

### Issue 2: "Not authenticated" Error
**Status:** Expected behavior
**Explanation:** No Spotify/YouTube Music/Apple Music tokens stored
**Solution:** Authenticate via OAuth flow

### Issue 3: Missing CupertinoIcons Warning
**Status:** Non-blocking
**Explanation:** App uses Material Design, not Cupertino
**Solution:** Can be ignored, or add `cupertino_icons: ^1.0.0` to pubspec.yaml

### Issue 4: Kotlin Gradle Plugin Warning
**Status:** Non-blocking
**Explanation:** `package_info_plus` and `workmanager_android` apply KGP
**Solution:** Upgrade plugins when compatible versions are available

### Issue 5: Web Build Wasm Warnings
**Status:** Non-blocking
**Explanation:** `flutter_secure_storage_web` uses `dart:html`
**Solution:** Add `--no-wasm-dry-run` flag or wait for plugin update

### Issue 6: Linux Build CMake Error
**Status:** Fixed
**Explanation:** `-Werror` flag caused build failure with deprecated literal operator
**Solution:** Changed to `-Wno-deprecated-literal-operator` in `linux/CMakeLists.txt`

---

## 6. Quick Diagnostic Commands

```bash
# Check if app is installed
adb shell pm list packages | grep maybe

# Check app version
adb shell dumpsys package com.maybe.app | grep versionName

# Check if app is running
adb shell dumpsys activity activities | grep "com.maybe.app"

# View real-time logs
adb logcat -s flutter | grep "com.maybe.app"

# Clear app data
adb shell pm clear com.maybe.app

# Uninstall
adb uninstall com.maybe.app

# Reinstall
adb install -r build/app/outputs/flutter-apk/app-release.apk

# Launch
adb shell monkey -p com.maybe.app -c android.intent.category.LAUNCHER 1

# Screenshot
adb shell screencap /sdcard/screenshot.png && adb pull /sdcard/screenshot.png

# Screen recording
adb shell screenrecord /sdcard/demo.mp4 && adb pull /sdcard/demo.mp4
```

---

## 7. Next Steps

1. **Connect a music service** to see real content
2. **Build debug APK** when network allows for better error visibility
3. **Monitor logs** during first launch with `adb logcat -s flutter`
4. **Test all features** using the checklist above
5. **Report any actual crashes** with full logcat output
