# May~be — Local Deployment & Run Guide

## 1. Prerequisites

### 1.1 Required Software

| Software | Version | Purpose | Install Command |
|----------|---------|---------|-----------------|
| **Flutter SDK** | 3.24.0+ | Frontend framework | `git clone https://github.com/flutter/flutter.git` |
| **Dart SDK** | 3.5.0+ | Language runtime | Included with Flutter |
| **JDK** | 17 | Android builds | `sudo pacman -S jdk17-openjdk` |
| **Android SDK** | API 36 | Android platform | `flutter doctor` will prompt |
| **Node.js** | 20+ | Backend runtime | `sudo pacman -S nodejs npm` |
| **PostgreSQL** | 16+ | Backend database | `sudo pacman -S postgresql` |
| **ADB** | Latest | Device deployment | `sudo pacman -S android-tools` |

### 1.2 Environment Variables

Add to `~/.bashrc` or `~/.zshrc`:

```bash
# Flutter
export PATH="$PATH:/home/aj/Ashwin200423/flutter/bin"
export PATH="$PATH:$HOME/flutter/bin/cache/dart-sdk/bin"

# Android
export ANDROID_HOME=/home/aj/Android/Sdk
export PATH="$PATH:$ANDROID_HOME/platform-tools"
export PATH="$PATH:$ANDROID_HOME/emulator"

# JDK 17
export JAVA_HOME=/usr/lib/jvm/java-17-openjdk
export PATH="$PATH:$JAVA_HOME/bin"

# Node.js
export PATH="$PATH:$(npm config get prefix)/bin"
```

Reload:
```bash
source ~/.bashrc
```

---

## 2. Project Setup

### 2.1 Clone Repository

```bash
git clone https://github.com/ashwin-j23/May~be.git
cd May~be
```

### 2.2 Install Dependencies

```bash
# Flutter dependencies
flutter pub get

# Backend dependencies
cd backend
npm install
cd ..
```

### 2.3 Configure Backend

```bash
cd backend

# Copy environment template
cp .env.example .env

# Edit .env with your settings
nano .env
```

`.env` file contents:
```env
DATABASE_URL="postgresql://postgres:password@localhost:5432/maybe_db"
JWT_SECRET="your-secret-key-here"
PATREON_WEBHOOK_SECRET="your-patreon-secret"
GITHUB_WEBHOOK_SECRET="your-github-secret"
OPENCOLLECTIVE_WEBHOOK_SECRET="your-oc-secret"
PORT=3000
NODE_ENV=development
```

### 2.4 Database Setup

```bash
# Start PostgreSQL
sudo systemctl start postgresql

# Create database
sudo -u postgres psql -c "CREATE DATABASE maybe_db;"

# Run migrations
cd backend
npm run prisma:generate
npm run prisma:migrate
cd ..
```

---

## 3. Build Commands

### 3.1 Android

```bash
# Release APK
flutter build apk --release --obfuscate --split-debug-info=build/app/outputs/symbols

# Output: build/app/outputs/flutter-apk/app-release.apk

# Debug APK (for testing)
flutter build apk --debug

# App Bundle (for Play Store)
flutter build appbundle --release --obfuscate --split-debug-info=build/app/outputs/symbols

# Output: build/app/outputs/bundle/release/app-release.aab
```

### 3.2 iOS (macOS only)

```bash
# iOS Simulator
flutter build ios --simulator

# iOS Device
flutter build ios --release

# Output: build/ios/iphoneos/Runner.app
```

### 3.3 Web

```bash
# Production build
flutter build web --release --web-renderer canvaskit

# Output: build/web/

# Serve locally
cd build/web
python3 -m http.server 8080
# Open http://localhost:8080
```

### 3.4 Linux

```bash
flutter build linux --release

# Output: build/linux/x64/release/bundle/maybe

# Run directly
./build/linux/x64/release/bundle/maybe
```

### 3.5 macOS

```bash
flutter build macos --release

# Output: build/macos/Build/Products/Release/maybe.app

# Run
open build/macos/Build/Products/Release/maybe.app
```

### 3.6 Windows

```bash
flutter build windows --release

# Output: build/windows/x64/Release/maybe.exe

# Run
./build/windows/x64/Release/maybe.exe
```

---

## 4. Run Commands

### 4.1 Flutter App

```bash
# Run on connected Android device
flutter run -d <device-id>

# Run on iOS simulator (macOS only)
flutter run -d <simulator-id>

# Run on Chrome
flutter run -d chrome

# Run on Linux desktop
flutter run -d linux

# Debug mode with verbose logging
flutter run --debug -v

# Profile mode
flutter run --profile

# With flavor
flutter run --flavor development --dart-define=FLUTTER_ENV=development
```

### 4.2 Backend Server

```bash
cd backend

# Development mode (with hot reload)
npm run dev

# Production mode
npm run start

# Backend runs at http://localhost:3000
```

### 4.3 Full Stack Startup

```bash
# Terminal 1: Start PostgreSQL
sudo systemctl start postgresql

# Terminal 2: Start backend
cd backend && npm run dev

# Terminal 3: Start Flutter app
cd /home/aj/Ashwin200423/project/May~be
flutter run -d <device-id>
```

---

## 5. ADB Deployment Commands

### 5.1 Device Management

```bash
# List connected devices
adb devices

# Check device info
adb shell getprop ro.build.version.release
adb shell getprop ro.product.model

# Unlock screen
adb shell input keyevent 82

# Reboot device
adb reboot
```

### 5.2 APK Installation

```bash
# Install APK
adb install -r build/app/outputs/flutter-apk/app-release.apk

# Install specific ABI
adb install -r build/app/outputs/apk/release/app-arm64-v8a-release.apk

# Uninstall
adb uninstall com.maybe.app

# Clear app data
adb shell pm clear com.maybe.app
```

### 5.3 App Launch & Debugging

```bash
# Launch app
adb shell monkey -p com.maybe.app -c android.intent.category.LAUNCHER 1

# Alternative launch
adb shell am start -n com.maybe.app/.MainActivity

# View logs
adb logcat -s flutter | grep "com.maybe.app"

# Clear logs
adb logcat -c

# Save logs to file
adb logcat -d > maybe_logs.txt
```

---

## 6. Testing Commands

```bash
# Run all tests
flutter test

# Run with coverage
flutter test --coverage

# Run specific test file
flutter test test/unit/services/spotify_adapter_test.dart

# Run integration tests
flutter test integration_test/app_flow_test.dart -d <device-id>

# Analyze code
flutter analyze

# Format code
dart format lib/ test/
```

---

## 7. Build Artifacts

| Platform | Artifact Path | Size |
|----------|--------------|------|
| Android APK | `build/app/outputs/flutter-apk/app-release.apk` | ~55 MB |
| Android AAB | `build/app/outputs/bundle/release/app-release.aab` | ~20 MB |
| iOS | `build/ios/iphoneos/Runner.app` | ~50 MB |
| Web | `build/web/` | ~15 MB |
| Linux | `build/linux/x64/release/bundle/maybe` | ~25 MB |
| macOS | `build/macos/Build/Products/Release/maybe.app` | ~30 MB |
| Windows | `build/windows/x64/Release/maybe.exe` | ~30 MB |

---

## 8. Quick Start Scripts

### 8.1 Android Quick Start

```bash
#!/bin/bash
# android_quickstart.sh

cd /home/aj/Ashwin200423/project/May~be

# Check device
adb devices

# Build and install
flutter clean
flutter pub get
flutter build apk --release
adb install -r build/app/outputs/flutter-apk/app-release.apk

# Launch
adb shell monkey -p com.maybe.app -c android.intent.category.LAUNCHER 1

echo "May~be installed and launched!"
```

### 8.2 Full Stack Quick Start

```bash
#!/bin/bash
# fullstack_start.sh

# Start PostgreSQL
sudo systemctl start postgresql

# Start backend
cd /home/aj/Ashwin200423/project/May~be/backend
npm run dev &
BACKEND_PID=$!

# Start Flutter
cd /home/aj/Ashwin200423/project/May~be
flutter run -d emulator-5554 &
FLUTTER_PID=$!

# Wait for Ctrl+C
trap "kill $BACKEND_PID $FLUTTER_PID" EXIT
wait
```

---

## 9. Troubleshooting

### 9.1 Common Issues

| Issue | Solution |
|-------|----------|
| `adb: command not found` | Install `android-tools` package |
| `JAVA_HOME not set` | Export JDK 17 path |
| `Gradle build fails` | Run `flutter clean && flutter pub get` |
| `Device not found` | Enable USB debugging, check cable |
| `App crashes on launch` | Check `adb logcat` for errors |
| `No audio playback` | Check audio permissions, volume |
| `OAuth fails` | Verify redirect URI in platform console |

### 9.2 Log Analysis

```bash
# Filter Flutter logs
adb logcat -s flutter | grep "com.maybe.app"

# Filter errors only
adb logcat *:E | grep "com.maybe.app"

# Filter by tag
adb logcat -s flutter:D AudioService:I

# Real-time with timestamps
adb logcat -v time | grep "com.maybe.app"
```

---

## 10. Production Deployment Checklist

- [ ] `flutter analyze` shows 0 errors
- [ ] `flutter test` passes
- [ ] Release APK builds successfully
- [ ] APK size is reasonable (< 100 MB)
- [ ] App installs and launches on device
- [ ] OAuth flows work for all platforms
- [ ] Audio playback works
- [ ] Offline downloads work
- [ ] Adaptive theme works
- [ ] Backend deploys successfully
- [ ] Environment variables configured
- [ ] Database migrations run
- [ ] CI/CD pipeline passes
