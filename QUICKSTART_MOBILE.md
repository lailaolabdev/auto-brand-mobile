# Digital Artisan Mobile App - Quick Start Guide

Get the Flutter app running in 5 minutes! ⚡

---

## Prerequisites

- Flutter SDK 3.5.0+
- Dart SDK
- iOS Simulator or Android Emulator
- Backend server running (`auto-brand-api`)

---

## Setup Steps

### 1. Install Dependencies
```bash
cd auto-brand-mobile
flutter pub get
```

### 2. Configure API URL

Edit `lib/core/constants/app_constants.dart`:

```dart
// For iOS Simulator
static const String apiBaseUrl = 'http://localhost:8080/api/v1';

// For Android Emulator
static const String apiBaseUrl = 'http://10.0.2.2:8080/api/v1';

// For Physical Device (use your computer's local IP)
static const String apiBaseUrl = 'http://192.168.1.100:8080/api/v1';
```

### 3. Start Backend Server

In a separate terminal:
```bash
cd ../auto-brand-api
./bin/server
```

Ensure backend is running on `http://localhost:8080`

### 4. Run the App

```bash
# List available devices
flutter devices

# Run on default device
flutter run

# Run on specific device
flutter run -d <device_id>
```

---

## Test the App

### Login Flow
1. Enter phone: `+1234567890`
2. Tap "Send Code"
3. Check backend logs for OTP (e.g., `123456`)
4. Enter OTP on verification screen
5. App navigates to onboarding or home

### Create Brand (First Time User)
1. Fill in brand name
2. Select industry
3. Choose brand tone
4. Tap "Continue"
5. Upload logo and product photos (or skip)
6. Navigate to home (Calendar screen)

### Explore Features
- **Calendar Tab**: View scheduled posts
- **Assets Tab**: Upload/view brand assets
- **Settings Tab**: Manage account & subscription

---

## Troubleshooting

### "Connection refused" error
- Make sure backend is running on port 8080
- Check API URL in constants matches your setup
- For Android emulator, use `10.0.2.2` instead of `localhost`
- For physical device, use your computer's local IP

### "No OTP received"
- Check backend terminal for logged OTP code
- SMS service is currently mock (logs to console)

### Build errors
```bash
flutter clean
flutter pub get
flutter run
```

---

## Quick Commands

```bash
# Install dependencies
flutter pub get

# Run app (hot reload enabled)
flutter run

# Run with specific device
flutter run -d <device_id>

# Build APK (Android)
flutter build apk

# Build iOS (requires Mac + Xcode)
flutter build ios

# Run tests
flutter test

# Analyze code
flutter analyze

# Format code
flutter format .
```

---

## Project Structure

```
lib/
├── main.dart                    # Entry point
├── core/                        # Core modules
│   ├── theme/                   # Design system
│   ├── network/                 # API client
│   ├── storage/                 # Secure storage
│   └── router/                  # Navigation
├── shared/                      # Shared models
└── features/                    # Feature modules
    ├── auth/                    # Login, OTP
    ├── brand/                   # Onboarding
    ├── calendar/                # Post calendar
    ├── assets/                  # Asset management
    ├── settings/                # Settings & account
    └── post/                    # Post details
```

---

## Environment Setup

### iOS Simulator
```bash
# List simulators
xcrun simctl list devices

# Open simulator
open -a Simulator

# Run app
flutter run -d <simulator_id>
```

### Android Emulator
```bash
# List emulators
flutter emulators

# Launch emulator
flutter emulators --launch <emulator_id>

# Run app
flutter run
```

---

## Common Issues

### 1. "Waiting for another flutter command to release the startup lock"
```bash
killall -9 dart
```

### 2. "CocoaPods not installed" (iOS)
```bash
sudo gem install cocoapods
cd ios && pod install
```

### 3. "Gradle build failed" (Android)
```bash
cd android
./gradlew clean
cd ..
flutter run
```

---

## Next Steps

1. ✅ Get the app running
2. Test login flow
3. Create a brand profile
4. Upload some assets
5. Explore the calendar view
6. Connect social accounts (requires OAuth setup)
7. Review code in `lib/` folder

---

**Happy coding! 🚀**

For detailed documentation, see:
- `PHASE4_COMPLETE.md` - Full implementation details
- `IMPLEMENTATION_GUIDE.md` - Architecture guide
- `README.md` - Project overview


