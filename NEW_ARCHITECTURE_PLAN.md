# 🏗️ New Architecture Implementation Plan

## 🎯 Goal
Transform the app from a "calendar app with hidden AI" into a **"Professional AI Branding Tool"** where content plan creation is the hero feature.

---

## 📊 Architecture Overview

### **Old Structure:**
```
Home = Calendar (passive viewing)
  └─ Settings → AI Planning (hidden)
```

### **New Structure:**
```
Home = Plans Dashboard (active creation)
  ├─ [+ Create New Plan] (hero button)
  ├─ Active Plans (3)
  ├─ Completed Plans (5)
  └─ Plan Detail View → Calendar → Posts
```

---

## 📱 Implementation Phases

### **Phase 1: Core Structure** ✅ (Starting Now)
- [x] Create Plans Dashboard Screen
- [x] Create Plan Card Widget
- [x] Create Plan Detail Screen
- [x] Update Bottom Navigation
- [x] Add Brand Switcher Component
- [x] Update Router Configuration

### **Phase 2: Data & API Integration**
- [ ] Create ContentPlan Model
- [ ] Update API endpoints in DioClient
- [ ] Fetch plans from backend
- [ ] Display real data
- [ ] Handle empty states

### **Phase 3: Enhanced Features**
- [ ] Plan filtering (Active/Completed)
- [ ] Plan actions menu (Edit/Delete/Duplicate)
- [ ] Calendar plan filter
- [ ] Plan statistics
- [ ] Search functionality

### **Phase 4: Polish & Testing**
- [ ] Loading states
- [ ] Error handling
- [ ] Animations
- [ ] Empty states
- [ ] Success feedback

---

## 🗂️ File Structure

```
lib/
├─ features/
│  ├─ plans/                          # NEW!
│  │  ├─ data/
│  │  │  └─ models/
│  │  │     └─ content_plan_model.dart
│  │  ├─ presentation/
│  │  │  ├─ screens/
│  │  │  │  ├─ plans_dashboard_screen.dart    # HOME!
│  │  │  │  └─ plan_detail_screen.dart
│  │  │  └─ widgets/
│  │  │     ├─ plan_card.dart
│  │  │     ├─ brand_switcher.dart
│  │  │     └─ empty_plans_state.dart
│  │
│  ├─ calendar/                       # UPDATED
│  │  └─ presentation/
│  │     └─ screens/
│  │        └─ calendar_screen.dart   # Add plan filter
│  │
│  ├─ content_planning/               # KEEP (Wizard)
│  │  └─ ... (existing wizard screens)
│  │
│  └─ ... (other features)
│
└─ core/
   └─ router/
      └─ app_router.dart              # UPDATED (new home)
```

---

## 🎨 Screens Specification

### **1. Plans Dashboard Screen (NEW HOME)**

**Purpose:** Primary landing screen showing all content plans

**Layout:**
```
┌────────────────────────────────────┐
│ 🏢 [Brand Switcher ▼]  👤 Profile │  ← AppBar
├────────────────────────────────────┤
│                                    │
│ ┌────────────────────────────────┐ │
│ │  🚀 Create New Content Plan   │ │  ← Hero Button
│ └────────────────────────────────┘ │
│                                    │
│ Active Plans (3)                   │
│ ───────────────────────────         │
│                                    │
│ [Plan Card 1]                      │
│ [Plan Card 2]                      │
│ [Plan Card 3]                      │
│                                    │
│ Completed Plans (5) →              │
│                                    │
└────────────────────────────────────┘
│  Plans  Calendar  Assets   More   │  ← Bottom Nav
└────────────────────────────────────┘
```

**Features:**
- Brand switcher dropdown (top-right)
- Large "Create" button (hero)
- Scrollable list of plans
- Status indicators (Active/Completed)
- Pull-to-refresh
- Empty state when no plans

**API Calls:**
- `GET /brands/current` - Current brand
- `GET /brands` - All brands (for switcher)
- **TODO: Backend needs** `GET /brands/current/content-plans`

**Workaround Until Backend Ready:**
- Use `GET /posts` grouped by plan_id from response
- Extract unique plans from posts
- Calculate stats from posts

---

### **2. Plan Card Widget**

**Purpose:** Display plan summary in dashboard

**Design:**
```
┌────────────────────────────────────┐
│ 📅 December Campaign         [⋮]  │  ← Name + Menu
│ ──────────────────────────────     │
│ 30 posts • 15 published • 15 left  │  ← Stats
│ 🟢 Active • Ends Dec 31, 2025      │  ← Status + Date
│ ─────────────────────────────      │
│ Goals: Awareness • Sales           │  ← Metadata
│ Instagram • Facebook               │  ← Platforms
└────────────────────────────────────┘
```

**Props:**
- `plan`: ContentPlan model
- `onTap`: Navigate to detail
- `onMenuTap`: Show actions menu

**Status Colors:**
- 🟢 Active = Green
- 🟡 Draft = Yellow
- 🔵 Completed = Blue
- 🔴 Failed = Red

---

### **3. Plan Detail Screen**

**Purpose:** Deep dive into a specific content plan

**Layout:**
```
┌────────────────────────────────────┐
│ ← December Campaign          [⋮]  │  ← AppBar
├────────────────────────────────────┤
│                                    │
│ 📊 Overview                        │
│ ──────────────                     │
│ 🗓️  Nov 28 - Dec 27, 2025         │
│ 📝  30 posts planned               │
│ ✅  15 published                   │
│ ⏰  15 scheduled                   │
│                                    │
│ 📅 Upcoming Posts (3)              │
│ ────────────────────               │
│ [Post Preview 1]                   │
│ [Post Preview 2]                   │
│ [Post Preview 3]                   │
│                                    │
│ [View All Posts in Calendar] →    │
│                                    │
│ ⚙️ Quick Actions                   │
│ ────────────────────               │
│ • Create More Content              │
│ • Export Calendar                  │
│ • Archive Plan                     │
│                                    │
└────────────────────────────────────┘
```

**Features:**
- Plan statistics
- Upcoming posts preview
- Quick actions menu
- Navigate to calendar filtered by this plan

**API Calls:**
- `GET /content-plans/:plan_id` (or workaround)
- `GET /posts?content_plan_id=...` (or all posts + filter)

---

### **4. Brand Switcher Widget**

**Purpose:** Quick brand switching

**Design:**
```
┌──────────────────────┐
│ 🏢 My Coffee Shop ▼ │  ← Current brand
└──────────────────────┘
       ↓ (tap)
┌──────────────────────────┐
│ My Coffee Shop       ✓  │  ← Current
│ My Bakery               │
│ Tech Startup            │
│ ─────────────────────   │
│ + Create New Brand      │
└──────────────────────────┘
```

**Features:**
- Shows current brand name
- Dropdown with all brands
- Quick create new brand
- Visual indicator for current

**API Calls:**
- `GET /brands` - List all brands
- `POST /brands/:id/select` - Switch brand

---

### **5. Updated Calendar Screen**

**Changes:**
- Add plan filter dropdown at top
- Show plan badge on each post
- Can filter by "All Plans" or specific plan
- Updated tab icon/label

**New Features:**
```
┌────────────────────────────────────┐
│ Calendar        Filter: All Plans ▼│
├────────────────────────────────────┤
│ November 2025                      │
│ S  M  T  W  T  F  S                │
│           1● 2● 3●                 │
│                                    │
│ Today's Posts (3)                  │
│ ────────────────                   │
│ 📅 [December Campaign]             │  ← Plan badge
│ 9:00 AM - Product Highlight        │
│                                    │
│ 📅 [Holiday Promo]                 │
│ 3:00 PM - Special Offer            │
└────────────────────────────────────┘
```

---

### **6. Updated Bottom Navigation**

**Old:**
```
Calendar | Assets | Settings
```

**New:**
```
Plans | Calendar | Assets | More
```

**Icons:**
- Plans: `Icons.dashboard` or `Icons.auto_awesome`
- Calendar: `Icons.calendar_today`
- Assets: `Icons.image` or `Icons.photo_library`
- More: `Icons.more_horiz` or `Icons.menu`

---

## 📦 Data Models

### **ContentPlan Model** (Enhanced)

```dart
class ContentPlan {
  final String id;
  final String brandId;
  final String name;
  final String status; // active, completed, draft
  final int totalPosts;
  final int publishedPosts;
  final int scheduledPosts;
  final int draftPosts;
  final DateTime startDate;
  final DateTime endDate;
  final DateTime createdAt;
  
  // Metadata from wizard
  final List<String> goals;
  final List<String> themes;
  final String targetAudience;
  final List<String> postingTimes;
  final String duration; // 7_days, 1_month, etc.
  
  // Calculated
  int get remainingPosts => totalPosts - publishedPosts;
  bool get isActive => status == 'active';
  bool get isCompleted => status == 'completed';
  String get statusIcon => isActive ? '🟢' : (isCompleted ? '🔵' : '🟡');
}
```

---

## 🔄 Router Changes

### **Old Router:**
```dart
initialLocation: '/login',
routes: [
  GoRoute('/home') → CalendarScreen,  // OLD HOME
  GoRoute('/assets'),
  GoRoute('/settings'),
  ...
]
```

### **New Router:**
```dart
initialLocation: '/login',
routes: [
  GoRoute('/home') → PlansDashboardScreen,  // NEW HOME!
  GoRoute('/plans/:id') → PlanDetailScreen,
  GoRoute('/calendar'),  // Moved from /home
  GoRoute('/assets'),
  GoRoute('/more'),  // Was /settings
  ...
]
```

### **Updated Redirects:**
```dart
// After login → Plans Dashboard
if (authenticated) return '/home';

// After brand creation → Plans Dashboard (not wizard)
if (brandCreated) return '/home';

// After asset upload → Plans Dashboard
if (assetsUploaded) return '/home';

// Wizard accessible from:
// 1. Big button on Plans Dashboard
// 2. Settings/More menu
```

---

## 🎨 Design Tokens

### **Plan Status Colors:**
```dart
static const activeGreen = Color(0xFF10B981);   // 🟢
static const completedBlue = Color(0xFF3B82F6); // 🔵
static const draftYellow = Color(0xFFF59E0B);   // 🟡
static const failedRed = Color(0xFFEF4444);     // 🔴
```

### **Card Design:**
```dart
decoration: BoxDecoration(
  color: AppColors.surface,
  borderRadius: BorderRadius.circular(16),
  boxShadow: [
    BoxShadow(
      color: Colors.black.withOpacity(0.05),
      blurRadius: 10,
      offset: Offset(0, 2),
    ),
  ],
)
```

---

## 🔌 API Integration Strategy

### **Current Available Endpoints:**
✅ `GET /brands` - List brands  
✅ `GET /brands/current` - Current brand  
✅ `POST /brands/:id/select` - Switch brand  
✅ `POST /brands/:id/content-plan` - Create plan  
✅ `GET /posts` - List all posts  
✅ `GET /posts/:id` - Get post  

### **Missing Endpoints (Workarounds):**

#### **1. List Content Plans**
**Need:** `GET /brands/current/content-plans`

**Workaround:**
```dart
// Get all posts for current brand
final posts = await dio.get('/posts');

// Group by content_plan_id (from wizard response)
// Extract unique plans
// Calculate stats per plan

// Frontend maintains plan metadata from wizard
```

#### **2. Get Plan Detail**
**Need:** `GET /content-plans/:plan_id`

**Workaround:**
```dart
// Filter posts by plan_id
final planPosts = allPosts.where((p) => p.planId == planId);

// Calculate stats from posts
final stats = {
  'total': planPosts.length,
  'published': planPosts.where((p) => p.status == 'posted').length,
  'scheduled': planPosts.where((p) => p.status == 'approved').length,
  'draft': planPosts.where((p) => p.status == 'draft').length,
};
```

#### **3. Store Plan Metadata**
**Strategy:** Use SecureStorage to cache wizard results

```dart
// After wizard completion
await storage.savePlan(planId, {
  'name': name,
  'goals': goals,
  'themes': themes,
  'audience': audience,
  'duration': duration,
  'createdAt': DateTime.now(),
});

// Retrieve for display
final plan = await storage.getPlan(planId);
```

---

## 📝 Implementation Checklist

### **Step 1: File Creation**
- [ ] `lib/features/plans/data/models/content_plan_model.dart`
- [ ] `lib/features/plans/presentation/screens/plans_dashboard_screen.dart`
- [ ] `lib/features/plans/presentation/screens/plan_detail_screen.dart`
- [ ] `lib/features/plans/presentation/widgets/plan_card.dart`
- [ ] `lib/features/plans/presentation/widgets/brand_switcher.dart`
- [ ] `lib/features/plans/presentation/widgets/empty_plans_state.dart`

### **Step 2: Update Existing**
- [ ] Update `app_router.dart` - new home route
- [ ] Update bottom navigation widget
- [ ] Update `calendar_screen.dart` - add plan filter
- [ ] Update `success_screen.dart` - redirect to dashboard

### **Step 3: Integration**
- [ ] Connect API endpoints
- [ ] Implement plan fetching
- [ ] Handle brand switching
- [ ] Add plan filtering
- [ ] Test complete flow

### **Step 4: Polish**
- [ ] Add loading states
- [ ] Add error handling
- [ ] Add empty states
- [ ] Add animations
- [ ] Update documentation

---

## 🚀 Timeline

**Phase 1: Core (Now)** - 2-3 hours
- Create all screens and widgets
- Update router and navigation
- Basic UI without real data

**Phase 2: Integration** - 1-2 hours
- Connect to API
- Implement workarounds
- Display real data

**Phase 3: Polish** - 1 hour
- Error handling
- Empty states
- Final touches

**Total Estimated Time:** 4-6 hours

---

## 🎯 Success Criteria

- ✅ Plans Dashboard is the home screen
- ✅ Create button is prominent and obvious
- ✅ Brand switching works seamlessly
- ✅ Multiple plans per brand visible
- ✅ Calendar shows posts from all plans
- ✅ User can navigate: Dashboard → Plan Detail → Calendar → Post
- ✅ Empty states are helpful and actionable
- ✅ App feels like a professional AI branding tool

---

## 📚 User Flow Comparison

### **Old Flow:**
```
Login → Calendar (confused, what now?)
         ↓
      Settings → Find AI Planning → Wizard → Back to Calendar
```

### **New Flow:**
```
Login → Plans Dashboard (clear: create content!)
         ↓
      [+ Create Plan] → Wizard → Success → Dashboard (see your plan!)
         ↓
      Tap Plan → Detail → Calendar → Edit Posts
```

---

## 🎨 Visual Identity

**App Name Display:** "AutoBrand AI" or just "AutoBrand"  
**Tagline:** "AI-Powered Content Planning"  
**Hero Action:** "Create New Content Plan"  
**Primary Color:** Purple/Blue (AI, creativity)  
**Secondary:** Green (success, growth)

---

**Ready to implement!** 🚀

This architecture makes AI content creation the **hero**, not a hidden feature!

