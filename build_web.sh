#!/bin/bash
set -e

echo "Building May~be for Web..."

flutter pub get
flutter pub run build_runner build --delete-conflicting-outputs
flutter build web --release --web-renderer canvaskit

echo "Web build complete!"
echo "Output: build/web/"
