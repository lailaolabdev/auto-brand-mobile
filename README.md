# Digital Artisan - Mobile App

Flutter mobile application for Digital Artisan - Automated brand social media presence.

## 📱 Project Status

**Phase 4 Implementation:** Foundation Complete  
**Platform Support:** iOS & Android  
**State Management:** Riverpod  
**Navigation:** GoRouter (to be implemented)  
**Backend:** Connected to auto-brand-api

---

## ✅ Completed

### Foundation (100%)
- ✅ Flutter project structure
- ✅ Design system implementation
  - Color palette (Artisan Indigo, Creative Coral, etc.)
  - Typography (Poppins font family)
  - Material 3 theme
- ✅ Network layer
  - Dio client with interceptors
  - JWT auto-refresh on 401
  - Error handling
- ✅ Secure storage wrapper
  - Token management
  - User preferences

### Dependencies Configured
- flutter_riverpod (state management)
- go_router (navigation)
- dio (networking)
- flutter_secure_storage (secure storage)
- google_fonts (Poppins typography)
- cached_network_image (image caching)
- image_picker (camera/gallery)
- webview_flutter (payment WebView)
- table_calendar (calendar view)
- pin_code_fields (OTP input)
- country_code_picker (phone input)

---

## 🚧 To Be Implemented

### Navigation & Routing (20% - Structure ready)
- [ ] GoRouter configuration
- [ ] Auth guards
- [ ] Deep linking

### Screens (0/11 Implemented)
#### Authentication Flow
- [ ] 1. Login Screen
- [ ] 2. Verify OTP Screen

#### Onboarding Flow
- [ ] 3. Brand Info Screen
- [ ] 4. Upload Assets Screen

#### Main Navigation
- [ ] 5. Calendar Dashboard (Tab 1)
- [ ] 6. Assets Library (Tab 2)
- [ ] 7. Settings Menu (Tab 3)

#### Detail Views
- [ ] 8. Post Detail Modal
- [ ] 9. Connect Accounts Screen
- [ ] 10. Subscription Plan Screen
- [ ] 11. Payment WebView Screen

### Features
- [ ] State management with Riverpod providers
- [ ] API integration (25 endpoints)
- [ ] Image upload functionality
- [ ] OAuth WebView flow
- [ ] Push notifications
- [ ] Error handling & retry logic
- [ ] Loading states & animations

---

## 🚀 Getting Started

### Prerequisites
- Flutter SDK 3.5.0+
- iOS development: Xcode 15+, CocoaPods
- Android development: Android Studio, JDK 17+
- Backend API running on localhost:8080

### Installation

```bash
# 1. Navigate to project
cd auto-brand-mobile

# 2. Get dependencies
flutter pub get

# 3. Run the app
flutter run
```

### Backend Connection

**Update API base URL in:**
`lib/core/constants/app_constants.dart`

```dart
// For iOS Simulator
static const String apiBaseUrl = 'http://localhost:8080/api/v1';

// For Android Emulator
static const String apiBaseUrl = 'http://10.0.2.2:8080/api/v1';

// For Physical Device (replace with your IP)
static const String apiBaseUrl = 'http://192.168.1.100:8080/api/v1';
```

### Start Backend Server

```bash
cd ../auto-brand-api
./bin/server
```

---

## 📁 Project Structure

```
lib/
├── main.dart                    # App entry point ✅
├── core/
│   ├── theme/                   # Design system ✅
│   │   ├── app_colors.dart      # Color palette
│   │   ├── app_text_styles.dart # Typography
│   │   └── app_theme.dart       # Material theme
│   ├── router/                  # Navigation ⏳
│   ├── network/                 # API client ✅
│   │   └── dio_client.dart
│   ├── storage/                 # Secure storage ✅
│   │   └── secure_storage.dart
│   └── constants/               # App constants ✅
│       └── app_constants.dart
├── features/                    # Feature modules ⏳
│   ├── auth/                    # Authentication
│   ├── brand/                   # Brand management
│   ├── calendar/                # Calendar & posts
│   ├── assets/                  # Asset library
│   ├── settings/                # Settings
│   └── post/                    # Post details
├── shared/                      # Shared code ⏳
│   ├── models/                  # Data models
│   ├── widgets/                 # Reusable widgets
│   └── utils/                   # Utility functions
└── config/                      # Configuration
```

---

## 🎨 Design System

### Colors
Based on specification:

| Color | Name | Hex | Usage |
|-------|------|-----|-------|
| Primary | Artisan Indigo | `#4F46E5` | Buttons, links, active states |
| Secondary | Creative Coral | `#FF8A65` | Highlights, badges |
| Background | Clean Canvas | `#F9FAFB` | Main background |
| Surface | Pure White | `#FFFFFF` | Cards, dialogs |
| Success | Green | `#10B981` | Approved status |
| Warning | Yellow | `#F59E0B` | Draft status |
| Error | Red | `#EF4444` | Failed status |

### Typography
Font: **Poppins**

- H1: 24px, Weight 600
- H2: 20px, Weight 600
- H3: 18px, Weight 600
- Body: 16px, Weight 400
- Caption: 14px, Weight 500
- Small: 12px, Weight 400

### Component Style
- Rounded corners: 12px
- Card elevation: 0 (flat design)
- Button padding: 16px vertical, 24px horizontal
- Input fields: Rounded with border

---

## 🔌 API Endpoints

All endpoints auto-configured in `DioClient`:
- Base URL: `http://localhost:8080/api/v1`
- Auth: JWT Bearer token (auto-added)
- Timeout: 30 seconds
- Auto token refresh on 401

### Authentication
- POST `/auth/request-otp`
- POST `/auth/verify-otp`
- POST `/auth/refresh-token`

### Brands
- GET `/brands`
- POST `/brands`
- GET `/brands/:id`
- PUT `/brands/:id`
- DELETE `/brands/:id`

### Posts
- GET `/posts`
- POST `/posts`
- GET `/posts/:id`
- PATCH `/posts/:id/approve`
- DELETE `/posts/:id`

### Assets
- POST `/brands/:id/assets`
- GET `/brands/:id/assets`
- DELETE `/brands/:id/assets/:asset_id`

*See `../auto-brand-api/API_DOCUMENTATION.md` for complete API reference.*

---

## 🧪 Development

### Run Tests
```bash
flutter test
```

### Build for Release

**iOS:**
```bash
flutter build ios --release
```

**Android:**
```bash
flutter build apk --release
flutter build appbundle --release
```

### Code Generation (when needed)
```bash
flutter pub run build_runner build --delete-conflicting-outputs
```

---

## 📚 Documentation

- **Implementation Guide**: `IMPLEMENTATION_GUIDE.md`
- **Backend API**: `../auto-brand-api/API_DOCUMENTATION.md`
- **Design Specification**: `../auto-brand-ai/doc/specification.md`

---

## 🎯 Next Steps

1. **Implement GoRouter navigation**
   - Define all routes
   - Add auth guards
   - Set up shell route for bottom nav

2. **Build authentication screens**
   - Login with phone input
   - OTP verification
   - Success navigation

3. **Create main navigation**
   - Bottom navigation bar (3 tabs)
   - Calendar, Assets, Settings

4. **Implement remaining screens**
   - Complete all 11 screens
   - Add state management
   - Integrate APIs

5. **Polish & test**
   - Error handling
   - Loading states
   - Animations
   - Platform testing

---

## 📝 Notes

### Current Status
- **Foundation**: ✅ Complete
- **Design System**: ✅ Complete
- **Network Layer**: ✅ Complete
- **Navigation**: 🚧 Structure ready
- **Screens**: 🚧 0/11 implemented
- **API Integration**: 🚧 Pending

### Estimated Completion
- **Week 1**: Auth + onboarding + main navigation
- **Week 2**: All screens implemented
- **Week 3**: API integration + polish

---

**Built with Flutter** for Digital Artisan 🎨
