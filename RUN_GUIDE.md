# 🚀 How to Run & Test the App

## Quick Start

### **1. iOS Simulator (Fastest - Recommended)**

```bash
# Launch iOS Simulator
open -a Simulator

# Or use Flutter command
flutter emulators --launch apple_ios_simulator

# Run the app on iOS
flutter run -d apple_ios_simulator
```

### **2. Android Emulator**

```bash
# Launch Android Emulator
flutter emulators --launch Pixel_3a_API_33_arm64-v8a

# Run the app on Android
flutter run -d Pixel_3a_API_33_arm64-v8a
```

### **3. Physical iOS Device**

```bash
# Connect your iPhone via USB
# Make sure it's trusted and unlocked

# List connected devices
flutter devices

# Run on connected device
flutter run
```

### **4. Physical Android Device**

```bash
# Enable Developer Mode on Android:
# Settings > About Phone > Tap "Build Number" 7 times
# Then enable USB Debugging in Developer Options

# Connect via USB
# Accept USB Debugging prompt on phone

# Run the app
flutter run
```

---

## 📋 All Available Commands

### **Check Setup**
```bash
# Check Flutter installation and issues
flutter doctor

# List all connected devices
flutter devices

# List available emulators
flutter emulators
```

### **Run App**
```bash
# Run on specific device
flutter run -d <device-id>

# Run in release mode (faster)
flutter run --release

# Run with hot reload enabled (default)
flutter run

# Run on all connected devices
flutter run -d all
```

### **Development Tools**
```bash
# Hot reload (press 'r' in terminal while app is running)
# Hot restart (press 'R' in terminal)
# Open DevTools (press 'V' in terminal)
# Take screenshot (press 's' in terminal)
# Quit (press 'q' in terminal)
```

### **Build for Release**
```bash
# iOS
flutter build ios --release

# Android APK
flutter build apk --release

# Android App Bundle (for Play Store)
flutter build appbundle --release
```

---

## 🔧 Backend Connection

Your app connects to the backend API. Update the URL based on where you're running:

**Edit:** `lib/core/constants/app_constants.dart`

```dart
// For iOS Simulator (localhost works)
static const String apiBaseUrl = 'http://localhost:8080/api/v1';

// For Android Emulator (special IP for host machine)
static const String apiBaseUrl = 'http://10.0.2.2:8080/api/v1';

// For Physical Device (use your computer's IP address)
// Find your IP: System Preferences > Network
static const String apiBaseUrl = 'http://192.168.1.100:8080/api/v1';
```

**Start your backend server:**
```bash
cd ../auto-brand-api
./bin/server
```

---

## 🎯 Device IDs Reference

From `flutter devices` output:
- **iOS Simulator**: `apple_ios_simulator`
- **Android Emulator**: `Pixel_3a_API_33_arm64-v8a`
- **macOS Desktop**: `macos`
- **Chrome Web**: `chrome`
- **Physical Device**: Will show actual device name

---

## 🐛 Troubleshooting

### **"No devices found"**
```bash
# For iOS: Launch simulator first
open -a Simulator

# For Android: Launch emulator first
flutter emulators --launch Pixel_3a_API_33_arm64-v8a

# Check doctor for issues
flutter doctor
```

### **Build Errors**
```bash
# Clean and rebuild
flutter clean
flutter pub get
flutter run
```

### **iOS Simulator Issues**
```bash
# Reset simulator
# In Simulator app: Device > Erase All Content and Settings

# Or rebuild
flutter clean
flutter pub get
pod install --project-directory=ios
flutter run
```

### **Android Emulator Issues**
```bash
# Cold boot emulator from Android Studio
# Or recreate emulator

# Clean Android build
flutter clean
cd android && ./gradlew clean && cd ..
flutter run
```

### **Font Loading Issues**
The app uses Google Fonts (Poppins) which downloads automatically on first run. Make sure you have internet connection.

---

## 📱 Testing on Physical Devices

### **iOS (Requires Apple Developer Account)**
1. Open `ios/Runner.xcworkspace` in Xcode
2. Select your device from the device menu
3. Click Run (▶️) or use `flutter run`
4. First time: Sign the app with your Apple ID in Xcode
   - Runner > Signing & Capabilities > Team > Add Account

### **Android**
1. Enable Developer Options on phone
2. Enable USB Debugging
3. Connect via USB and accept prompt
4. Run `flutter run`
5. Works without any account!

---

## 🎨 Development Workflow

**Recommended workflow:**
1. Launch simulator/emulator
2. Run `flutter run` in terminal
3. Make code changes
4. Press `r` for hot reload (keeps app state)
5. Press `R` for hot restart (fresh start)
6. Press `q` to quit

**VS Code Users:**
- Use the built-in Flutter extension
- Click "Run > Start Debugging" (F5)
- Select device from status bar

---

## 📊 Performance Testing

```bash
# Run in profile mode (between debug and release)
flutter run --profile

# Run in release mode (fastest, no debugging)
flutter run --release

# Measure performance
flutter run --trace-startup
```

---

## 🌐 Network Debugging

Since the app connects to your backend API:

**Test API connection:**
1. Make sure backend server is running on port 8080
2. Check console logs in Flutter app for network requests
3. Use DevTools Network tab (press 'V' while app running)

**Debug network issues:**
- iOS Simulator: localhost works ✅
- Android Emulator: Use 10.0.2.2 instead of localhost
- Physical Device: Use your computer's IP address
- Check firewall settings if connection fails

---

## ✅ Quick Checklist

- [ ] Flutter installed (`flutter doctor` passes)
- [ ] Dependencies installed (`flutter pub get`)
- [ ] Device/simulator launched
- [ ] Backend API running (if needed)
- [ ] Correct API URL configured
- [ ] Run `flutter run`

---

**Need help?**
- Flutter docs: https://docs.flutter.dev
- Common issues: `flutter doctor`
- Device not detected: Check USB cable, enable developer mode

