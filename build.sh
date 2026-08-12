#!/bin/bash
set -e

echo "=== Building SoundBridge for Deployment ==="

# Ensure Flutter is available
FLUTTER="/home/aj/Ashwin200423/flutter/bin/flutter"
export PATH="/home/aj/.local/bin:/tmp/bin:$PATH"

# Install dependencies
echo "Installing dependencies..."
$FLUTTER pub get

# Run analysis
echo "Running analysis..."
$FLUTTER analyze lib/

# Build for Linux
echo "Building for Linux..."
$FLUTTER build linux --release

echo "=== Build Complete ==="
echo "Binary location: build/linux/x64/release/bundle/soundbridge"
