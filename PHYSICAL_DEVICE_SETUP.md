# 📱 Running on Physical Devices - Complete Guide

## 🍎 **Option 1: iPhone/iPad (iOS Device)**

### **Step-by-Step Setup**

#### **1. Connect Your iPhone**
- Connect iPhone to Mac using USB cable
- **Unlock your iPhone**
- If prompted "Trust This Computer?" - tap **Trust**
- Enter your iPhone passcode if asked

#### **2. Verify Device is Detected**
```bash
flutter devices
```
You should see your iPhone listed (e.g., "Max's iPhone")

#### **3. Configure Code Signing in Xcode**

**First time only - you need to sign the app:**

```bash
# Open the Xcode workspace
open ios/Runner.xcworkspace
```

**In Xcode:**
1. Click **Runner** in the left sidebar (top item)
2. Select **Runner** target (under TARGETS)
3. Go to **Signing & Capabilities** tab
4. Check ✅ **Automatically manage signing**
5. Click **Team** dropdown
   - If you have Apple Developer Account: Select your team
   - If not: Click **Add Account** → Sign in with your Apple ID
6. Change **Bundle Identifier** to something unique:
   - Change from: `com.example.autoBrandMobile`
   - To: `com.yourname.autoBrandMobile` (or similar)
7. Xcode will automatically provision the app

#### **4. Run the App**

**From Terminal:**
```bash
flutter run
```

**Or from Xcode:**
- Select your iPhone from device menu (top bar)
- Click the ▶️ Play button

#### **5. Trust Developer on iPhone**

**First time running:**
1. App will install but may show "Untrusted Developer"
2. On iPhone: **Settings** → **General** → **VPN & Device Management**
3. Tap your Apple ID
4. Tap **Trust "Your Apple ID"**
5. Tap **Trust** in the popup
6. Run the app again from Xcode or `flutter run`

---

## 🤖 **Option 2: Android Phone (Easier - No Account Required!)**

### **Step-by-Step Setup**

#### **1. Enable Developer Mode on Your Android Phone**

1. Open **Settings**
2. Scroll to **About Phone** (or **About Device**)
3. Find **Build Number**
4. **Tap "Build Number" 7 times** rapidly
5. You'll see "You are now a developer!"

#### **2. Enable USB Debugging**

1. Go back to **Settings**
2. Find **Developer Options** (usually in System or near About Phone)
3. Enable **USB Debugging**
4. Enable **Install via USB** (if available)

#### **3. Connect Your Phone**

1. Connect Android phone to Mac using USB cable
2. On phone: When "Allow USB Debugging?" popup appears → **Allow**
3. Check "Always allow from this computer" ✅
4. Tap **OK**

#### **4. Verify Device is Detected**

```bash
flutter devices
```

You should see your Android device listed:
```
Android SDK built for arm64 • <device-id> • android-arm64 • Android 13 (API 33)
```

#### **5. Run the App**

```bash
flutter run
```

That's it! No signing required for Android! 🎉

---

## 🚀 **Running on Connected Device**

### **If Only One Device Connected:**
```bash
flutter run
```

### **If Multiple Devices Connected:**
```bash
# List devices
flutter devices

# Run on specific device
flutter run -d <device-id>

# Example:
flutter run -d 00008030-001C34E83411402E  # iOS device ID
flutter run -d emulator-5554                # Android device ID
```

### **Development Mode (Recommended):**
```bash
# Run with hot reload enabled (default)
flutter run

# While running:
# Press 'r' → Hot reload
# Press 'R' → Hot restart
# Press 'V' → Open DevTools
# Press 'q' → Quit
```

### **Release Mode (Production Performance):**
```bash
flutter run --release
```

---

## 🔧 **Backend API Configuration for Physical Devices**

When running on a real device, `localhost` won't work because the device is not your computer.

### **Find Your Computer's IP Address:**

**On Mac:**
1. **System Preferences** → **Network**
2. Select your connection (Wi-Fi or Ethernet)
3. Note the IP address (e.g., `192.168.1.100`)

**Or use Terminal:**
```bash
ifconfig | grep "inet " | grep -v 127.0.0.1
```

### **Update API URL:**

Edit: `lib/core/constants/app_constants.dart`

```dart
class AppConstants {
  // Replace with your computer's IP address
  static const String apiBaseUrl = 'http://192.168.1.100:8080/api/v1';
  
  // Make sure your backend is accessible from your local network
}
```

### **Important Notes:**
- ✅ Both devices must be on the **same WiFi network**
- ✅ Make sure your **backend server is running**
- ✅ Check firewall settings if connection fails

---

## 🐛 **Troubleshooting**

### **iOS Device Not Showing**
```bash
# Check if device is detected by system
system_profiler SPUSBDataType | grep iPhone

# Restart both devices
# 1. Unplug iPhone
# 2. Close Xcode
# 3. Restart Mac
# 4. Reconnect iPhone
```

### **"Untrusted Developer" on iOS**
- Go to: **Settings** → **General** → **VPN & Device Management**
- Trust your developer certificate

### **"Code Signing Required" Error**
- Open `ios/Runner.xcworkspace` in Xcode
- Configure signing as described in Step 3 above
- Change Bundle Identifier to something unique

### **Android Device Not Detected**
```bash
# List Android devices
adb devices

# If shows "unauthorized":
# - Disconnect and reconnect phone
# - Accept USB debugging prompt on phone

# If not showing at all:
# - Try different USB cable
# - Try different USB port
# - Enable "Transfer files" or "PTP" mode on phone
```

### **"insufficient permissions for device" (Android)**
```bash
# Kill and restart adb server
adb kill-server
adb start-server
adb devices
```

### **App Crashes on Real Device**
1. Check backend API URL is correct (use IP, not localhost)
2. Check both devices on same WiFi
3. Check backend logs for errors
4. Use `flutter run` in terminal to see error logs

---

## 📊 **Performance Testing**

Physical devices give real-world performance:

```bash
# Profile mode (performance profiling)
flutter run --profile

# Release mode (production speed)
flutter run --release

# With observatory (debugging tools)
flutter run --observatory-port=8888
```

---

## 🔍 **Debugging on Physical Devices**

### **View Console Logs:**
```bash
# iOS
flutter logs

# Android
adb logcat | grep flutter
```

### **DevTools:**
```bash
# While app is running, press 'V'
# Or run:
flutter pub global activate devtools
flutter pub global run devtools
```

### **Network Inspector:**
- Open DevTools (press 'V')
- Go to Network tab
- See all API requests/responses

---

## ✅ **Quick Checklist**

### **For iOS:**
- [ ] iPhone connected via USB
- [ ] iPhone unlocked and trusted
- [ ] Code signed in Xcode (first time only)
- [ ] Developer certificate trusted on iPhone (first time only)
- [ ] `flutter devices` shows your iPhone
- [ ] Run `flutter run`

### **For Android:**
- [ ] Developer Mode enabled (tap Build Number 7 times)
- [ ] USB Debugging enabled
- [ ] Phone connected via USB
- [ ] USB debugging prompt accepted on phone
- [ ] `flutter devices` shows your Android device
- [ ] Run `flutter run`

### **For Both:**
- [ ] Backend API URL updated with your computer's IP
- [ ] Backend server is running
- [ ] Both devices on same WiFi network
- [ ] Firewall allows connections

---

## 🎯 **What to Do Now**

### **1. Connect Your Device:**
- **iOS**: Connect iPhone via USB → Unlock → Trust
- **Android**: Enable Developer Mode → USB Debugging → Connect

### **2. Verify Connection:**
```bash
flutter devices
```

### **3. Run the App:**
```bash
flutter run
```

### **4. If iOS Signing Error:**
```bash
open ios/Runner.xcworkspace
# Then follow signing steps above
```

---

## 💡 **Tips**

- **Android is easier**: No developer account needed, just enable USB debugging
- **iOS requires signing**: But free Apple ID works for development
- **Use WiFi debugging**: Once setup, you can debug over WiFi (no cable needed)
- **Multiple devices**: Test on both iOS and Android for best coverage
- **Hot reload works**: Make changes and press 'r' instantly see them on device

---

**Ready to test on your device!** 🚀

Just connect your phone, run `flutter devices` to verify, then `flutter run`!

