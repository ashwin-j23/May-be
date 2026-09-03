# May~be — Local APK Deployment, Security Analysis & Debugging Guide

## Table of Contents
1. [Environment Setup](#environment-setup)
2. [Android Emulator Configuration](#android-emulator-configuration)
3. [Building the APK](#building-the-apk)
4. [Deploying to Emulator/Device](#deploying-to-emulatordevice)
5. [Static Security Analysis](#static-security-analysis)
6. [Dynamic Security Analysis](#dynamic-security-analysis)
7. [Debugging & Iterative Development](#debugging--iterative-development)
8. [Runtime Analysis & Monitoring](#runtime-analysis--monitoring)
9. [Network Traffic Analysis](#network-traffic-analysis)
10. [Automated Testing](#automated-testing)
11. [Troubleshooting](#troubleshooting)

---

## 1. Environment Setup

### 1.1 Prerequisites

```bash
# Update system
sudo pacman -Syu

# Install Android SDK platform-tools
sudo pacman -S android-tools

# Install ADB and fastboot
sudo pacman -S android-sdk-platform-tools

# Install Java 17 (REQUIRED for AGP 9)
sudo pacman -S jdk17-openjdk

# Install Android Studio (optional but recommended for emulator)
sudo pacman -S android-studio
```

### 1.2 Environment Variables

Add to `~/.bashrc` or `~/.zshrc`:

```bash
export ANDROID_HOME=/home/aj/Android/Sdk
export PATH="$PATH:$ANDROID_HOME/platform-tools"
export PATH="$PATH:$ANDROID_HOME/emulator"
export JAVA_HOME=/usr/lib/jvm/java-17-openjdk
export PATH="$PATH:$JAVA_HOME/bin"
```

Reload:
```bash
source ~/.bashrc
```

### 1.3 Verify Installation

```bash
adb version
# Android Debug Bridge version 1.0.41+

java -version
# openjdk version "17.0.x"

flutter --version
# Flutter 3.24.0+ | Dart 3.5.0+
```

---

## 2. Android Emulator Configuration

### 2.1 Create AVD via Android Studio

1. Open **Android Studio** → **Tools** → **AVD Manager**
2. Click **Create Virtual Device**
3. Select device: **Pixel 6** (recommended for modern testing)
4. Select image: **Tiramisu (API 33)** or **UpsideDownCake (API 34)**
5. Name: `May~be_Emulator`
6. Graphics: **Hardware - GLES 2.0**
7. Storage: **4096 MB** minimum
8. Click **Finish**

### 2.2 Create AVD via Command Line

```bash
# List available system images
sdkmanager --list | grep "system-images;android-"

# Install a system image (example: API 34)
sdkmanager "system-images;android-34;google_apis;x86_64"

# Create AVD
avdmanager create avd -n May~be_Emulator -k "system-images;android-34;google_apis;x86_64" -d pixel_6

# Start emulator
emulator -avd May~be_Emulator -netdelay none -netspeed full
```

### 2.3 Emulator Configuration for Security Analysis

```bash
# Start with specific network conditions for testing
emulator -avd May~be_Emulator \
  -netdelay none \
  -netspeed full \
  -no-snapshot \
  -wipe-data \
  -no-boot-anim \
  -gpu swiftshader_indirect

# For detailed packet capture testing
emulator -avd May~be_Emulator \
  -netfast \
  -qemu -netdev user,id=net0,hostfwd=tcp::5555-:5555,hostfwd=tcp::8080-:8080
```

### 2.4 Verify Emulator Connection

```bash
# Wait for emulator to boot (check boot completion)
adb wait-for-device shell 'while [[ -z $(getprop sys.boot_completed) ]]; do sleep 1; done;'

# List devices
adb devices
# Expected: emulator-5554 device

# Check Android version
adb shell getprop ro.build.version.release
# Expected: 14 or 34

# Unlock screen
adb shell input keyevent 82
```

---

## 3. Building the APK

### 3.1 Configure JDK 17

```bash
# Set Flutter to use JDK 17
flutter config --jdk-dir=/usr/lib/jvm/java-17-openjdk

# Verify
flutter doctor -v | grep "Java version"
# Expected: Java version 17.0.x
```

### 3.2 Clean and Build

```bash
cd /home/aj/Ashwin200423/project/May~be

# Clean previous builds
flutter clean

# Get dependencies
flutter pub get

# Build release APK with obfuscation
flutter build apk --release \
  --obfuscate \
  --split-debug-info=build/app/outputs/symbols

# Build location
# build/app/outputs/flutter-apk/app-release.apk
```

### 3.3 Build Debug APK (For Analysis)

```bash
# Debug build with debugging enabled
flutter build apk --debug

# Location
# build/app/outputs/flutter-apk/app-debug.apk
```

### 3.4 Build App Bundle

```bash
flutter build appbundle --release \
  --obfuscate \
  --split-debug-info=build/app/outputs/symbols

# Location
# build/app/outputs/bundle/release/app-release.aab
```

### 3.5 Verify APK

```bash
# Check APK info
aapt dump badging build/app/outputs/flutter-apk/app-release.apk | head -20

# Check permissions
aapt dump permissions build/app/outputs/flutter-apk/app-release.apk

# Check certificate
apksigner verify --verbose build/app/outputs/flutter-apk/app-release.apk
```

---

## 4. Deploying to Emulator/Device

### 4.1 Install on Emulator

```bash
# Ensure emulator is running
adb devices
# Expected: emulator-5554 device

# Install APK
adb install -r build/app/outputs/flutter-apk/app-release.apk

# Verify installation
adb shell pm list packages | grep maybe
# Expected: package:com.maybe.app
```

### 4.2 Install on Physical Device

```bash
# Enable USB debugging on device
# Connect via USB

# Verify connection
adb devices
# Expected: <serial-number> device

# Install
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

### 4.3 Wireless Installation

```bash
# Connect device via WiFi (requires initial USB connection)
adb tcpip 5555
adb connect <device-ip>:5555

# Install wirelessly
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

### 4.4 Launch the App

```bash
# Launch via ADB
adb shell monkey -p com.maybe.app -c android.intent.category.LAUNCHER 1

# Or via activity manager
adb shell am start -n com.maybe.app/.MainActivity

# Check if app is running
adb shell dumpsys activity activities | grep com.maybe.app
```

---

## 5. Static Security Analysis

### 5.1 Install Analysis Tools

```bash
# Install MobSF dependencies
sudo pacman -S python-pip python-virtualenv

# Install APKTool
sudo pacman -S apktool

# Install Jadx (Java Decompiler)
sudo pacman -S jadx

# Install apksigner
sudo pacman -S android-sdk-build-tools

# Install Androguard
pip install androguard

# Install MobSF
git clone https://github.com/MobSF/Mobile-Security-Framework-MobSF.git
cd Mobile-Security-Framework-MobSF
./setup.sh
```

### 5.2 APK Information Extraction

```bash
# Extract APK contents
apktool d build/app/outputs/flutter-apk/app-release.apk -o apk_extracted/

# Decompile to Java
jadx build/app/outputs/flutter-apk/app-release.apk -d apk_decompiled/

# View AndroidManifest.xml
aapt dump xmltree build/app/outputs/flutter-apk/app-release.apk AndroidManifest.xml

# List permissions
aapt dump permissions build/app/outputs/flutter-apk/app-release.apk
```

### 5.3 Static Analysis with Androguard

```python
# analysis.py
from androguard.misc import AnalyzeAPK

apk, dalvik, analysis = AnalyzeAPK("build/app/outputs/flutter-apk/app-release.apk")

# Permissions
print("Permissions:", apk.get_permissions())

# Activities
print("Activities:", apk.get_activities())

# Services
print("Services:", apk.get_services())

# Custom URL schemes
print("Intent Filters:", apk.get_intent_filters("activity"))

# Certificate info
print("Certificate:", apk.get_certificate())
```

Run:
```bash
python analysis.py
```

### 5.4 MobSF Analysis

```bash
# Start MobSF
cd Mobile-Security-Framework-MobSF
./run.sh

# Access at http://localhost:8000
# Upload APK via web interface
# Review: Static Analysis, Security Score, Manifest Analysis, Code Analysis
```

### 5.5 Security Checklist

| Check | Command | Expected |
|-------|---------|----------|
| Debuggable | `aapt dump badging app-release.apk \| grep debug` | Should NOT contain `debuggable` |
| Backup allowed | `aapt dump badging app-release.apk \| grep backup` | Should be `false` |
| Network security | Check `res/xml/network_security_config.xml` | No cleartext unless required |
| Certificate pinning | Search for `CertificatePinner` in code | Should be present |
| ProGuard/R8 | Check `mapping.txt` in symbols dir | Should exist |
| Min SDK | `aapt dump badging \| grep sdkVersion` | 21+ |
| Target SDK | `aapt dump badging \| grep targetSdkVersion` | 36 |

---

## 6. Dynamic Security Analysis

### 6.1 Frida Setup

```bash
# Install Frida
pip install frida-tools

# List processes
frida-ps -U

# Attach to May~be
frida -U -f com.maybe.app -l script.js --no-pause

# Monitor SSL pinning bypass
frida -U -f com.maybe.app -l ssl-pinning-bypass.js
```

### 6.2 Objection Setup

```bash
# Install Objection
pip install objection

# Run with Frida
objection --gadget com.maybe.app explore

# Commands inside objection:
# android root bypass
# android sslpinning disable
# android hooking watch class com.maybe.app.auth.TokenVault
# android hooking watch method com.maybe.app.auth.TokenVault.getTokens
# dump all classes
# dump all methods
```

### 6.3 Xposed/Frida Scripts

```javascript
// monitor_intents.js
Java.perform(function() {
    var Intent = Java.use("android.content.Intent");
    Intent.getParcelableExtra.implementation = function(key) {
        console.log("[*] getParcelableExtra called: " + key);
        return this.getParcelableExtra(key);
    };
});
```

```bash
frida -U -f com.maybe.app -l monitor_intents.js --no-pause
```

### 6.4 Runtime Permission Monitoring

```bash
# Monitor permission grants
adb logcat | grep -E "GRANT|DENY|PERMISSION"

# Check granted permissions
adb shell dumpsys package com.maybe.app | grep grantedPermissions
```

---

## 7. Debugging & Iterative Development

### 7.1 Debug Mode Setup

```bash
# Build debug APK
flutter build apk --debug

# Install debug APK
adb install -r build/app/outputs/flutter-apk/app-debug.apk

# Enable debugging
adb shell setprop debug.flutter.multi-engine true
```

### 7.2 Attach Debugger

```bash
# From Flutter project root
flutter attach

# Or specify device
flutter attach -d emulator-5554
```

### 7.3 Android Studio Debugging

1. Open project in Android Studio
2. **Run** → **Attach debugger to Android process**
3. Select `com.maybe.app`
4. Set breakpoints in:
   - `lib/core/auth/spotify_auth.dart`
   - `lib/core/audio/audio_handler.dart`
   - `lib/core/platform/spotify_adapter.dart`
5. Interact with app to trigger breakpoints

### 7.4 VS Code Debugging

```json
// .vscode/launch.json
{
  "version": "0.2.0",
  "configurations": [
    {
      "name": "May~be Debug",
      "request": "launch",
      "type": "dart",
      "program": "lib/main.dart",
      "args": ["--dart-define=FLUTTER_ENV=development"]
    }
  ]
}
```

### 7.5 Hot Reload / Hot Restart

```bash
# Run in debug mode first
flutter run --debug

# In another terminal, trigger hot reload
flutter hot-reload

# Or hot restart
flutter hot-restart
```

### 7.6 Logcat Filtering

```bash
# Flutter logs
adb logcat -s flutter

# Filter by tag
adb logcat -s flutter:D | grep "May~be"

# Save logs to file
adb logcat -d > flutter_logs.txt

# Clear logcat
adb logcat -c
```

---

## 8. Runtime Analysis & Monitoring

### 8.1 CPU Profiling

```bash
# Start profiling
adb shell am profile start com.maybe.app /sdcard/maybe_profile.trace

# Interact with app

# Stop profiling
adb shell am profile stop com.maybe.app

# Pull trace
adb pull /sdcard/maybe_profile.trace

# Analyze in Android Studio
# File → Open → maybe_profile.trace
```

### 8.2 Memory Analysis

```bash
# Dump memory
adb shell am dumpheap com.maybe.app /sdcard/maybe_heap.hprof

# Pull and analyze
adb pull /sdcard/maybe_heap.hprof
# Open in Android Studio Memory Profiler
```

### 8.3 Battery Usage

```bash
# Check battery stats
adb shell dumpsys batterystats com.maybe.app

# Reset stats
adb shell dumpsys batterystats --reset

# After usage, check again
adb shell dumpsys batterystats com.maybe.app > battery_stats.txt
```

### 8.4 Network Usage

```bash
# Check network stats
adb shell dumpsys netstats com.maybe.app

# Monitor active connections
adb shell cat /proc/net/tcp6
```

---

## 9. Network Traffic Analysis

### 9.1 mitmproxy Setup

```bash
# Install mitmproxy
pip install mitmproxy

# Start proxy
mitmproxy --listen-port 8080

# Configure emulator to use proxy
adb shell settings put global http_proxy 10.0.2.2:8080

# Install mitmproxy CA certificate on device
adb push ~/.mitmproxy/mitmproxy-ca-cert.crt /sdcard/
# Then install via Settings → Security → Install from storage
```

### 9.2 Wireshark Capture

```bash
# Capture from emulator interface
sudo wireshark -i any -k -f "host 10.0.2.2"

# Or use tcpdump on device
adb shell tcpdump -i any -p -s 0 -w /sdcard/capture.pcap

# Pull capture
adb pull /sdcard/capture.pcap
```

### 9.3 Charles Proxy

```bash
# Install Charles
sudo pacman -S charles-proxy

# Start Charles
# Proxy → Proxy Settings → HTTP Proxy port 8888

# Configure emulator WiFi proxy:
# Settings → Network & Internet → Wi-Fi → Long press network → Modify network
# Advanced → Proxy → Manual → Host: 10.0.2.2, Port: 8888
```

---

## 10. Automated Testing

### 10.1 Unit Tests

```bash
cd /home/aj/Ashwin200423/project/May~be

# Run all tests
flutter test

# Run with coverage
flutter test --coverage

# Generate coverage report
genhtml coverage/lcov.info -o coverage/html
```

### 10.2 Widget Tests

```bash
# Run specific test file
flutter test test/widget/features/home_screen_test.dart

# Run with tags
flutter test --tags integration
```

### 10.3 Integration Tests

```bash
# Run on emulator
flutter test integration_test/app_flow_test.dart -d emulator-5554
```

### 10.4 ADB Instrumentation Tests

```bash
# Run Android instrumentation tests
adb shell am instrument -w \
  com.maybe.app.test/androidx.test.runner.AndroidJUnitRunner
```

---

## 11. Troubleshooting

### 11.1 Common Issues

| Issue | Solution |
|-------|----------|
| `adb: command not found` | `sudo pacman -S android-tools` |
| Emulator won't start | Check HAXM/KVM: `sudo modprobe kvm_intel` |
| APK install fails | `adb uninstall com.maybe.app` then reinstall |
| App crashes on launch | Check `adb logcat` for stack trace |
| No network in emulator | Check proxy settings, disable if using host network |
| Debugger won't attach | Ensure debug APK is installed, not release |
| Gradle build fails | Verify JDK 17 is set: `flutter config --jdk-dir` |

### 11.2 Logcat Filtering Cheatsheet

```bash
# Flutter logs only
adb logcat -s flutter

# Error logs only
adb logcat *:E

# Filter by package
adb logcat | grep "com.maybe.app"

# Filter by tag
adb logcat -s flutter:D AudioService:I

# Save full log
adb logcat -d > full_log.txt

# Real-time log with timestamps
adb logcat -v time | grep "com.maybe.app"
```

### 11.3 Emulator Performance Tuning

```bash
# Start with hardware acceleration
emulator -avd May~be_Emulator -gpu host

# Increase RAM
# In AVD Manager → Edit → Memory: 4096 MB

# Disable animations for faster testing
adb shell settings put global window_animation_scale 0
adb shell settings put global transition_animation_scale 0
adb shell settings put global animator_duration_scale 0
```

---

## 12. Complete Workflow Example

```bash
# 1. Start emulator
emulator -avd May~be_Emulator -netdelay none -netspeed full &
adb wait-for-device
adb shell input keyevent 82  # Unlock

# 2. Build and install
cd /home/aj/Ashwin200423/project/May~be
flutter clean && flutter pub get
flutter build apk --debug
adb install -r build/app/outputs/flutter-apk/app-debug.apk

# 3. Launch
adb shell monkey -p com.maybe.app -c android.intent.category.LAUNCHER 1

# 4. Attach debugger
flutter attach

# 5. Monitor logs
adb logcat -s flutter | tee debug_session.log

# 6. Run static analysis
jadx build/app/outputs/flutter-apk/app-debug.apk -d analysis/

# 7. Run tests
flutter test

# 8. Iterate
# Make code changes...
flutter run --debug  # Hot reload
```

---

## 13. Security Analysis Quick Reference

| Tool | Purpose | Command |
|------|---------|---------|
| `apktool` | Decompile APK | `apktool d app.apk -o out/` |
| `jadx` | Java decompiler | `jadx app.apk -d out/` |
| `aapt` | APK info extraction | `aapt dump badging app.apk` |
| `apksigner` | Signature verification | `apksigner verify --verbose app.apk` |
| `Frida` | Dynamic instrumentation | `frida -U -f com.maybe.app -l script.js` |
| `Objection` | Runtime exploration | `objection --gadget com.maybe.app explore` |
| `Androguard` | Python static analysis | `python analysis.py` |
| `MobSF` | Automated security scan | Upload APK to http://localhost:8000 |
| `mitmproxy` | Traffic interception | `mitmproxy --listen-port 8080` |
| `adb logcat` | Runtime logs | `adb logcat -s flutter` |
| `Stetho` | Chrome DevTools for Android | Add dependency, enable in app |
| `LeakCanary` | Memory leak detection | Add dependency |

---

## 14. Important Notes

- **JDK 17 is mandatory** for building with AGP 9.0.1 + Gradle 9.3.0
- **Never analyze production APKs** on shared networks without consent
- **Use debug builds** for development and analysis
- **Enable verbose logging** during analysis: `flutter run --verbose`
- **Snapshot your emulator** before testing to easily reset state
- **Document all findings** with timestamps and ADB command outputs
