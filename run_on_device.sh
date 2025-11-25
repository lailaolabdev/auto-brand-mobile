#!/bin/bash

# Quick script to run the app on connected iPhone

echo "🚀 Running app on connected device..."
echo ""

# Set proper encoding for CocoaPods
export LANG=en_US.UTF-8

# Run Flutter
flutter run --verbose

# Note: If you get device detection issues, run from Xcode instead

