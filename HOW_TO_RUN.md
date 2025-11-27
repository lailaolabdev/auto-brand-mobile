# 🚀 How to Run the Mobile App

## Quick Start

### 1. Run from Terminal (Best for Debug Console)

```bash
# Navigate to project directory
cd /Users/maxbookpro/workspace/project/appzap-project-premium/auto-brand-mobile

# Run the app
flutter run
```

---

## 🎮 Hot Reload Controls

Once the app is running, you'll see:

```
Flutter run key commands.
r Hot reload. 🔥🔥🔥
R Hot restart.
h List all available interactive commands.
d Detach (terminate "flutter run" but leave application running).
c Clear the screen
q Quit (terminate the application on the device).
```

### Hot Reload vs Hot Restart

| Command | Key | When to Use |
|---------|-----|-------------|
| **Hot Reload** | `r` | Most code changes (UI, functions, variables) |
| **Hot Restart** | `R` | State changes, new imports, app structure changes |

**For your new changes, press `R` (Hot Restart)** because we added new imports!

---

## 📱 Running on Different Devices

### iOS Simulator

```bash
# List available simulators
flutter devices

# Run on specific iOS simulator
flutter run -d "iPhone 15 Pro"

# Or just
flutter run
# Flutter will auto-select iOS simulator if available
```

### Android Emulator

```bash
# Make sure Android emulator is running first
# Then run:
flutter run -d emulator-5554

# Or
flutter run
# Flutter will auto-select Android emulator
```

### Physical Device (iOS)

```bash
# Connect iPhone via USB
# Make sure device is trusted

# Run
flutter run -d "Your iPhone Name"
```

### Physical Device (Android)

```bash
# Enable Developer Mode on Android
# Enable USB Debugging
# Connect via USB

# Run
flutter run -d <device-id>
```

---

## 🐛 Debug Console Output

### What You'll See

When running `flutter run` in terminal, you'll see all debug output:

```bash
==================== API RESPONSE DEBUG ====================
Status Code: 201
Response Data Type: _InternalLinkedHashMap<String, dynamic>
Response Data: {id: 550e8400-..., name: MK, industry: Technology}
Response Keys: [id, user_id, name, industry, tone, created_at]
===========================================================
Extracted Brand ID: 550e8400-...
```

### Log Levels

```dart
print('Regular log');           // Shows in console
debugPrint('Debug info');       // Shows in debug mode
developer.log('Detailed log');  // More detailed logging
```

---

## 🔥 Hot Reload Tips

### ✅ Hot Reload Works For:
- UI changes (widgets, layouts)
- Function implementations
- Variable values
- Text and styles

### ❌ Hot Restart Required For:
- New imports
- New packages
- App initialization
- State management changes
- New routes

### Example Workflow

1. Make code changes
2. Save file (Cmd+S / Ctrl+S)
3. Press `r` in terminal for hot reload
4. If it doesn't work, press `R` for hot restart
5. If still broken, press `q` and run `flutter run` again

---

## 🎯 Running with Specific Options

### Run in Release Mode (faster, no debug)
```bash
flutter run --release
```

### Run in Profile Mode (performance testing)
```bash
flutter run --profile
```

### Run in Debug Mode (default, with hot reload)
```bash
flutter run --debug
# Or just
flutter run
```

### Run with Verbose Logging
```bash
flutter run -v
```

### Clear Build and Run
```bash
flutter clean
flutter pub get
flutter run
```

---

## 🖥️ Multiple Ways to Run

### 1. Terminal (Best for Debug Console) ⭐
```bash
cd /Users/maxbookpro/workspace/project/appzap-project-premium/auto-brand-mobile
flutter run
```

**Pros:**
- See all debug output
- Full control with keyboard shortcuts
- Best for debugging API calls
- Can see print statements clearly

### 2. VS Code
1. Open project in VS Code
2. Press `F5` or Run > Start Debugging
3. Debug console appears in bottom panel
4. Hot reload: Click ⚡ icon or press `Cmd+S`

### 3. Android Studio / IntelliJ
1. Open project
2. Click ▶️ Run button
3. Debug console appears in "Run" tab
4. Hot reload: Click ⚡ icon or press `Cmd+\`

### 4. Cursor (if Flutter extension installed)
1. Similar to VS Code
2. Press `F5` or use Run menu

---

## 📊 Monitoring API Calls

### In Your Terminal, You'll See:

```bash
# When you login
REQUEST[POST] => PATH: /auth/request-otp
RESPONSE[200] => PATH: /auth/request-otp

# When you create a brand
REQUEST[POST] => PATH: /brands
==================== API RESPONSE DEBUG ====================
Status Code: 201
Response Data: {id: 550e8400-..., name: MK, ...}
===========================================================
RESPONSE[201] => PATH: /brands

# When you upload assets
REQUEST[POST] => PATH: /brands/550e8400-.../assets
Logo uploaded: https://s3.amazonaws.com/...
RESPONSE[201] => PATH: /brands/550e8400-.../assets
```

---

## 🔧 Troubleshooting

### App Won't Run?

```bash
# 1. Clean build
flutter clean

# 2. Get dependencies
flutter pub get

# 3. Check devices
flutter devices

# 4. Run again
flutter run
```

### Hot Reload Not Working?

1. Try Hot Restart (`R`)
2. If still broken, quit (`q`) and run again
3. Check for syntax errors
4. Make sure file is saved

### Can't See Debug Output?

- Make sure you're running from terminal, not just clicking "Run"
- Check that `print()` statements are in the code path being executed
- Try adding more `print()` statements to trace execution

### iOS Simulator Issues?

```bash
# Reset simulator
xcrun simctl erase all

# Or open Simulator and: Device > Erase All Content and Settings
```

### Android Emulator Issues?

```bash
# Check running emulators
adb devices

# Restart ADB
adb kill-server
adb start-server
```

---

## 🎯 Recommended Setup for Development

### Terminal 1: Backend
```bash
cd ../auto-brand-api
./bin/server
```

### Terminal 2: Mobile App
```bash
cd auto-brand-mobile
flutter run
```

### Keep Both Visible
- Split terminal screen
- Use tmux or iTerm2 split panes
- Monitor both API and mobile logs

---

## 📱 Device-Specific Notes

### iOS Simulator
- Logs appear in terminal
- Console output is colored
- Can simulate different iPhone models
- Shake gesture: Hardware > Shake

### Android Emulator
- Logs appear in terminal
- Can also use `adb logcat` for system logs
- Slower than iOS simulator usually

### Physical Devices
- Best for testing real performance
- Camera, GPS, sensors work properly
- Must trust computer on first connect

---

## ⌨️ Keyboard Shortcuts Summary

| Key | Action |
|-----|--------|
| `r` | Hot reload (fast, preserves state) |
| `R` | Hot restart (slower, resets state) |
| `h` | Help (show all commands) |
| `q` | Quit app |
| `d` | Detach (app keeps running) |
| `c` | Clear console |
| `p` | Toggle performance overlay |
| `P` | Toggle platform (iOS/Android styles) |
| `o` | Toggle platform (iOS/Android) |
| `z` | Toggle construction lines |

---

## 🎉 Quick Test After Your Changes

1. **Start the app:**
   ```bash
   flutter run
   ```

2. **Watch for initialization logs:**
   ```
   Launching lib/main.dart on iPhone 15 Pro in debug mode...
   Running Gradle task 'assembleDebug'...
   ✓ Built build/app/outputs/flutter-apk/app-debug.apk.
   ```

3. **Test brand creation:**
   - Fill out the form
   - Click "Continue"
   - Watch terminal for debug output:
   ```
   ==================== API RESPONSE DEBUG ====================
   Status Code: 201
   Response Data: {...}
   ===========================================================
   ```

4. **If you see errors:**
   - Read the error in terminal
   - Check the API response structure
   - The error dialog will also show on screen

---

## 🔍 Advanced Debugging

### Enable More Logging

Add to your code:
```dart
import 'dart:developer' as developer;

developer.log('Detailed message', name: 'my.app.category');
```

### Performance Monitoring
```bash
# Press 'p' while app is running to see performance overlay
# Shows FPS, frame rendering time, etc.
```

### Widget Inspector
```bash
# Press 'w' to open widget inspector in browser
# Shows widget tree and properties
```

---

## ✅ You're Ready!

Now you can:
- ✅ Run the app with debug console
- ✅ Use hot reload for fast development
- ✅ See all API debug output
- ✅ Monitor app behavior in real-time
- ✅ Quickly iterate and test changes

**Run the app now:** `flutter run` 🚀

