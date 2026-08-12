#!/bin/bash
set -e

echo "Building May~be for Android..."

flutter pub get
flutter pub run build_runner build --delete-conflicting-outputs
flutter build apk --release --obfuscate --split-debug-info=build/app/outputs/symbols
flutter build appbundle --release --obfuscate --split-debug-info=build/app/outputs/symbols

echo "Android build complete!"
echo "APK: build/app/outputs/flutter-apk/app-release.apk"
echo "AAB: build/app/outputs/bundle/release/app-release.aab"
