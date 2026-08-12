#!/bin/bash
set -e

echo "Building May~be for iOS..."

flutter pub get
flutter pub run build_runner build --delete-conflicting-outputs
cd ios && pod install && cd ..
flutter build ios --release --no-codesign --obfuscate --split-debug-info=build/ios/symbols

echo "iOS build complete!"
echo "App: build/ios/iphoneos/Runner.app"
echo "Symbols: build/ios/symbols/"
