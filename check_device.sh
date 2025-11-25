#!/bin/bash

# Quick script to check for connected devices and run the app

echo "🔍 Checking for connected devices..."
echo ""

# Check for devices
DEVICES=$(flutter devices 2>&1)

echo "$DEVICES"
echo ""

# Count number of actual devices (not desktop or web)
DEVICE_COUNT=$(echo "$DEVICES" | grep -E "(iOS|Android|iPad|iPhone)" | grep -v "macOS" | wc -l | xargs)

if [ "$DEVICE_COUNT" -eq 0 ]; then
    echo "❌ No physical devices detected yet."
    echo ""
    echo "📱 To connect your device:"
    echo ""
    echo "For iPhone:"
    echo "  1. Connect via USB cable"
    echo "  2. Unlock your iPhone"
    echo "  3. Tap 'Trust' when prompted"
    echo "  4. Run this script again"
    echo ""
    echo "For Android:"
    echo "  1. Enable Developer Mode (Settings > About Phone > Tap 'Build Number' 7 times)"
    echo "  2. Enable USB Debugging (Settings > Developer Options)"
    echo "  3. Connect via USB cable"
    echo "  4. Accept USB debugging prompt on phone"
    echo "  5. Run this script again"
    echo ""
    echo "Then run: flutter run"
    exit 1
else
    echo "✅ Found $DEVICE_COUNT device(s)!"
    echo ""
    read -p "🚀 Do you want to run the app now? (y/n) " -n 1 -r
    echo ""
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        echo ""
        echo "🏃 Running app..."
        flutter run
    else
        echo ""
        echo "👍 Device is ready! Run 'flutter run' when you're ready."
    fi
fi

