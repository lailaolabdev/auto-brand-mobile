# Flutter Mobile App - Implementation Guide

## 🎯 Project Status

**Phase 4 Implementation:** IN PROGRESS  
**Project Structure:** ✅ Complete  
**Design System:** ✅ Complete  
**Network Layer:** ✅ Complete  
**Screens:** 0/11 implemented

---

## ✅ Completed Components

### 1. Project Structure
```
lib/
├── core/                    ✅ Setup complete
│   ├── theme/              ✅ Colors, typography, theme
│   ├── router/             ⏳ Needs implementation
│   ├── network/            ✅ Dio client with interceptors
│   ├── storage/            ✅ Secure storage wrapper
│   └── constants/          ✅ App constants
├── features/               ⏳ Needs screen implementations
└── shared/                 ⏳ Needs widgets
```

### 2. Design System ✅
- **AppColors**: All colors from specification (Artisan Indigo, Creative Coral, etc.)
- **AppTextStyles**: Typography with Poppins font (H1-H3, Body, Caption)
- **AppTheme**: Complete Material 3 theme with rounded corners

### 3. Network Layer ✅
- **DioClient**: Configured with base URL, timeouts
- **Auth Interceptor**: Auto-adds JWT token, handles 401 refresh
- **Error Interceptor**: Maps HTTP errors to user-friendly messages
- **Logging Interceptor**: Logs requests/responses

### 4. Storage Layer ✅
- **SecureStorage**: Wrapper for flutter_secure_storage
- Stores: access_token, refresh_token, user_id, phone_number, current_brand_id

---

## 📋 Remaining Implementation

### Screens to Build (11 Total)

#### **Auth Flow** (Screens 1-2)
1. **Login Screen**
   - Phone input + country code picker
   - "Send Code" button
   - Validation

2. **Verify OTP Screen**
   - 6-digit PIN input
   - "Verify" button
   - Resend OTP

#### **Onboarding** (Screens 3-4)
3. **Brand Info Screen**
   - Name, industry, tone inputs
   - Form validation
   - "Next" button

4. **Upload Assets Screen**
   - Logo upload (circular preview)
   - Product photos (grid)
   - "Create Brand" button

#### **Main Navigation** (Screens 5-7)
5. **Calendar Dashboard** - Tab 1
   - Month/week calendar
   - Post list cards
   - Status badges
   - Brand selector dropdown

6. **Assets Library** - Tab 2
   - Two tabs: Logo / Products
   - Grid view
   - Add FAB
   - Delete option

7. **Settings Menu** - Tab 3
   - Grouped list
   - Navigation items
   - Logout

#### **Detail Views** (Screens 8-11)
8. **Post Detail Modal**
   - Image display
   - Caption editing
   - Approve/Regenerate buttons

9. **Connect Accounts Screen**
   - Platform list
   - Connect/Disconnect buttons
   - OAuth WebView

10. **Subscription Plan Screen**
    - Pricing card
    - Benefits list
    - Upgrade button

11. **Payment WebView Screen**
    - Full-screen WebView
    - Phajay URL

---

## 🚀 Quick Implementation Steps

### Step 1: Install Dependencies
```bash
cd auto-brand-mobile
flutter pub get
```

### Step 2: Run the App
```bash
# For iOS simulator
flutter run -d "iPhone 15"

# For Android emulator
flutter run -d emulator-5554

# Update API base URL in lib/core/constants/app_constants.dart
# For Android emulator: http://10.0.2.2:8080/api/v1
# For iOS simulator: http://localhost:8080/api/v1
```

### Step 3: Test Backend Connection
Ensure your backend is running:
```bash
cd ../auto-brand-api
./bin/server
```

---

## 📱 Screen Implementation Priority

**Week 1: Core Flow**
1. Login → OTP → Success (Days 1-2)
2. Brand creation onboarding (Day 3)
3. Calendar with bottom nav (Days 4-5)

**Week 2: Features**
4. Assets screen (Day 6)
5. Settings screen (Day 7)
6. Post detail modal (Day 8)
7. Social connections (Day 9)
8. Subscription + Payment (Day 10)

**Week 3: Polish**
9. Error handling everywhere (Days 11-12)
10. Loading states (Day 13)
11. Animations & UX (Days 14-15)

---

## 🎨 Design System Usage

### Colors
```dart
import 'package:auto_brand_mobile/core/theme/app_colors.dart';

Container(
  color: AppColors.primary,  // Artisan Indigo
  child: Text(
    'Hello',
    style: TextStyle(color: AppColors.surface),
  ),
)
```

### Typography
```dart
import 'package:auto_brand_mobile/core/theme/app_text_styles.dart';

Text(
  'Header',
  style: AppTextStyles.h1,  // 24px, weight 600
)

Text(
  'Body text',
  style: AppTextStyles.body,  // 16px, weight 400
)
```

### Buttons
```dart
// Primary button (uses theme)
ElevatedButton(
  onPressed: () {},
  child: Text('Send Code'),
)

// Secondary button
OutlinedButton(
  onPressed: () {},
  child: Text('Regenerate'),
)
```

### Cards
```dart
Card(
  child: Padding(
    padding: EdgeInsets.all(16),
    child: Column(
      children: [
        // Content with 12px rounded corners
      ],
    ),
  ),
)
```

---

## 🔌 API Integration Examples

### Authentication
```dart
import 'package:dio/dio.dart';
import 'package:auto_brand_mobile/core/network/dio_client.dart';

final dio = DioClient().dio;

// Request OTP
try {
  final response = await dio.post('/auth/request-otp', data: {
    'phone_number': '+1234567890',
  });
  // Show success message
} on DioException catch (e) {
  // Show error: e.error
}

// Verify OTP
final response = await dio.post('/auth/verify-otp', data: {
  'phone_number': '+1234567890',
  'code': '123456',
});

final accessToken = response.data['access_token'];
await SecureStorage().saveAccessToken(accessToken);
```

### Fetch Brands
```dart
// GET /brands (token auto-added by interceptor)
final response = await dio.get('/brands');
final List brands = response.data['brands'];
```

### Create Brand
```dart
final response = await dio.post('/brands', data: {
  'name': 'My Brand',
  'industry': 'Technology',
  'tone': 'Professional',
});
```

### Upload Asset
```dart
FormData formData = FormData.fromMap({
  'file': await MultipartFile.fromFile(imagePath),
  'type': 'logo',
});

final response = await dio.post(
  '/brands/$brandId/assets',
  data: formData,
);
```

---

## 🧩 Widget Structure Examples

### Post Card Widget
```dart
class PostCard extends StatelessWidget {
  final Post post;
  final VoidCallback onTap;

  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: CachedNetworkImage(
          imageUrl: post.imageUrl,
          width: 60,
          height: 60,
          fit: BoxFit.cover,
        ),
        title: Text(
          post.caption,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Row(
          children: [
            Icon(Icons.schedule, size: 14),
            SizedBox(width: 4),
            Text(formatDate(post.scheduledTime)),
          ],
        ),
        trailing: StatusBadge(status: post.status),
        onTap: onTap,
      ),
    );
  }
}
```

### Status Badge Widget
```dart
class StatusBadge extends StatelessWidget {
  final String status;

  Color get color {
    switch (status) {
      case 'draft': return AppColors.warning;
      case 'approved': return AppColors.success;
      case 'posted': return AppColors.primary;
      case 'failed': return AppColors.error;
      default: return AppColors.textSecondary;
    }
  }

  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        status.toUpperCase(),
        style: AppTextStyles.small.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
```

---

## 🎯 Next Steps

1. **Implement Navigation (GoRouter)**
   - Define routes
   - Auth guards
   - Shell route for bottom nav

2. **Build Auth Screens**
   - Login screen with phone input
   - OTP verification screen
   - Success navigation

3. **Build Main Navigation**
   - Bottom navigation bar
   - Three tab screens

4. **Implement Calendar Screen**
   - table_calendar integration
   - Post list view
   - Pull to refresh

5. **Complete Remaining Screens**
   - Assets, Settings, Details

6. **Add State Management**
   - Riverpod providers
   - API integration
   - State persistence

7. **Testing & Polish**
   - Error handling
   - Loading states
   - Animations

---

## 📚 Documentation

- **Backend API**: See `../auto-brand-api/API_DOCUMENTATION.md`
- **Design Spec**: See `../auto-brand-ai/doc/specification.md`
- **Color Palette**: All colors defined in `lib/core/theme/app_colors.dart`

---

**Status:** Foundation complete, ready for screen implementation! 🚀


