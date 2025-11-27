# 🎨 AI Content Planning Wizard - Implementation Plan

## 🎯 Overview

Implementing the **AI-Powered Marketing Consultant** as the core app experience.

---

## 📱 User Flow

```
Login → Verify OTP → Create Brand → Upload Assets
                    ↓
        🆕 AI CONTENT PLANNING WIZARD
                    ↓
    Step 1: Business Goals (Chat Interface)
    Step 2: Content Themes Selection
    Step 3: Target Audience & Timing
    Step 4: Package Selection (7d/1m/3m/6m)
    Step 5: Review & Confirm
                    ↓
    AI Generates Posts (Progress Screen)
                    ↓
    Success! → Navigate to Calendar
                    ↓
    Calendar filled with 30/90/180 posts
```

---

## 🎨 Screens to Implement (7 screens)

### **1. Content Planning Intro** 
`lib/features/content_planning/presentation/screens/planning_intro_screen.dart`

**Purpose:** Welcome screen, explain the AI consultation

**UI Elements:**
- Hero illustration/animation
- Title: "Let's Plan Your Content"
- Description text
- "Start Planning" button

---

### **2. Business Goals**
`lib/features/content_planning/presentation/screens/goals_screen.dart`

**Purpose:** Select business goals

**UI Elements:**
- Multi-select cards
- Options:
  - 📈 Increase Brand Awareness
  - 💰 Drive More Sales
  - 👥 Engage Community
  - 🚀 Launch Products
  - 📚 Educate Audience
  - 🎯 Build Authority
- Continue button (min 2 selected)

---

### **3. Content Themes**
`lib/features/content_planning/presentation/screens/themes_screen.dart`

**Purpose:** Choose content types

**UI Elements:**
- Multi-select checkboxes
- Options:
  - Product Highlights
  - Brand Story
  - Customer Testimonials
  - Behind-the-Scenes
  - Tips & Tutorials
  - Special Offers
  - Events & News
  - Industry Insights
- Continue button (min 2 selected)

---

### **4. Audience & Timing**
`lib/features/content_planning/presentation/screens/audience_timing_screen.dart`

**Purpose:** Define target audience and posting times

**UI Elements:**
- Target Audience text field
- Best Posting Times (multi-select):
  - Morning (6-10 AM)
  - Midday (10 AM-2 PM)
  - Afternoon (2-6 PM)
  - Evening (6-10 PM)
- Continue button

---

### **5. Package Selection** ⭐ KEY SCREEN
`lib/features/content_planning/presentation/screens/package_selection_screen.dart`

**Purpose:** Choose content package & duration

**UI Elements:**
- 4 Package cards:

```
┌─────────────────────┐
│ 🌟 STARTER          │
│ 7 Days              │
│ 7 Posts             │
│ Perfect to start    │
│ FREE TRIAL          │
└─────────────────────┘

┌─────────────────────┐
│ ⭐ GROWTH   POPULAR │
│ 1 Month             │
│ 30 Posts            │
│ Build presence      │
│ $29/month           │
└─────────────────────┘

┌─────────────────────┐
│ 🚀 PRO              │
│ 3 Months            │
│ 90 Posts            │
│ Serious growth      │
│ $79 (Save 15%)      │
└─────────────────────┘

┌─────────────────────┐
│ 💎 ENTERPRISE       │
│ 6 Months            │
│ 180 Posts           │
│ Maximum impact      │
│ $149 (Save 20%)     │
└─────────────────────┘
```

- Continue button

---

### **6. Review & Confirm**
`lib/features/content_planning/presentation/screens/review_confirm_screen.dart`

**Purpose:** Show summary before generation

**UI Elements:**
- Summary card:
  - Package: Growth Plan
  - Duration: 1 Month
  - Posts: 30
  - Themes: List selected
  - Audience: Text
  - Schedule: Times
  - Price: $29/month
- Edit button
- Generate Content button (primary)

---

### **7. Generating Progress**
`lib/features/content_planning/presentation/screens/generating_screen.dart`

**Purpose:** Show progress while AI generates

**UI Elements:**
- Animated spinner
- Progress bar (0-100%)
- Status messages:
  - "Analyzing your brand..."
  - "Creating captions..."
  - "Selecting images..."
  - "Scheduling posts..."
- Cannot navigate away

---

### **8. Success Screen**
`lib/features/content_planning/presentation/screens/success_screen.dart`

**Purpose:** Celebrate completion, show next steps

**UI Elements:**
- Success animation/confetti
- Stats:
  - ✅ 30 posts generated
  - 📅 Scheduled Nov 28 - Dec 27
  - 🎯 Ready to review
- Next Steps:
  - "View Calendar" button (primary)
  - "Plan More" button (secondary)

---

## 🔌 API Integration

### **Endpoint:**
```dart
POST /brands/:id/content-plan
```

### **Request Body:**
```json
{
  "goals": [
    "increase_awareness",
    "drive_sales"
  ],
  "content_themes": [
    "product_highlights",
    "brand_story",
    "customer_stories"
  ],
  "target_audience": "Young professionals, 25-35, urban, health-conscious",
  "posting_times": ["10:00", "15:00"],
  "duration": "1_month",
  "posts_count": 30
}
```

### **Response:**
```json
{
  "plan_id": "550e8400-e29b-41d4-a716-446655440000",
  "posts_generated": 30,
  "start_date": "2025-11-28",
  "end_date": "2025-12-27",
  "status": "completed"
}
```

---

## 📁 File Structure

```
lib/features/content_planning/
├── domain/
│   └── models/
│       ├── content_plan_model.dart
│       └── package_model.dart
├── presentation/
│   ├── screens/
│   │   ├── planning_intro_screen.dart
│   │   ├── goals_screen.dart
│   │   ├── themes_screen.dart
│   │   ├── audience_timing_screen.dart
│   │   ├── package_selection_screen.dart
│   │   ├── review_confirm_screen.dart
│   │   ├── generating_screen.dart
│   │   └── success_screen.dart
│   └── widgets/
│       ├── goal_card.dart
│       ├── theme_checkbox.dart
│       ├── package_card.dart
│       └── progress_indicator.dart
└── data/
    └── constants/
        ├── goals_data.dart
        ├── themes_data.dart
        └── packages_data.dart
```

---

## 🎨 Design System

### **Colors:**
- Primary Actions: `AppColors.primary` (#4F46E5)
- Success: `AppColors.success` (#10B981)
- Premium Badge: Gold gradient
- Free Badge: Green

### **Typography:**
- Screen Titles: `AppTextStyles.h1` (24px, bold)
- Card Titles: `AppTextStyles.h3` (18px, semibold)
- Body: `AppTextStyles.body` (16px, regular)
- Captions: `AppTextStyles.caption` (14px, regular)

### **Spacing:**
- Screen Padding: 24px
- Card Margin: 12px
- Section Spacing: 32px
- Element Spacing: 16px

---

## 🔄 State Management

Using `StatefulWidget` with state variables:

```dart
class ContentPlanningState {
  List<String> selectedGoals;
  List<String> selectedThemes;
  String targetAudience;
  List<String> postingTimes;
  String selectedPackage; // "7_days", "1_month", etc.
  int postsCount;
  bool isGenerating;
  String? planId;
}
```

---

## 🚀 Navigation Flow

### **Entry Points:**

**1. After Upload Assets (Main Flow):**
```dart
UploadAssetsScreen 
  → Complete Setup 
  → ContentPlanningIntroScreen
```

**2. From Settings (Anytime):**
```dart
SettingsScreen 
  → "Plan Content" menu item 
  → ContentPlanningIntroScreen
```

**3. From Empty Calendar:**
```dart
CalendarScreen 
  → FAB "Plan Content" 
  → ContentPlanningIntroScreen
```

### **Screen Transitions:**
```dart
PlanningIntroScreen 
  ↓ Start Planning
GoalsScreen
  ↓ Continue
ThemesScreen
  ↓ Continue
AudienceTimingScreen
  ↓ Continue
PackageSelectionScreen
  ↓ Select Package
ReviewConfirmScreen
  ↓ Generate Content
GeneratingScreen (full screen, no back)
  ↓ API completes
SuccessScreen
  ↓ View Calendar
CalendarScreen (with new posts!)
```

---

## ✅ Implementation Checklist

### **Phase 1: Core Screens (2-3 hours)**
- [ ] Create file structure
- [ ] Implement PlanningIntroScreen
- [ ] Implement GoalsScreen with multi-select
- [ ] Implement ThemesScreen with checkboxes
- [ ] Implement AudienceTimingScreen
- [ ] Test navigation flow

### **Phase 2: Package & Payment (1-2 hours)**
- [ ] Implement PackageSelectionScreen
- [ ] Create package cards with pricing
- [ ] Add popular/best value badges
- [ ] Implement ReviewConfirmScreen
- [ ] Show complete summary

### **Phase 3: Generation & API (1-2 hours)**
- [ ] Implement GeneratingScreen
- [ ] Add animated progress
- [ ] Connect to POST /brands/:id/content-plan
- [ ] Handle API response
- [ ] Implement SuccessScreen

### **Phase 4: Integration (1 hour)**
- [ ] Add entry point from UploadAssetsScreen
- [ ] Add "Plan Content" to Settings menu
- [ ] Add FAB to empty Calendar
- [ ] Update router with new routes
- [ ] Test complete flow

### **Phase 5: Polish (1 hour)**
- [ ] Add animations/transitions
- [ ] Add loading states
- [ ] Add error handling
- [ ] Add user-friendly messages
- [ ] Test on device

---

## 🎯 Success Metrics

After implementation, user should be able to:
1. ✅ Complete wizard in ~2 minutes
2. ✅ Select goals, themes, audience
3. ✅ Choose package (7d/1m/3m/6m)
4. ✅ Review summary before confirming
5. ✅ See real-time generation progress
6. ✅ View 30+ AI-generated posts in calendar
7. ✅ Edit/approve posts before publishing

---

## 🔮 Future Enhancements

- [ ] Save wizard progress (resume later)
- [ ] AI chat interface for goals
- [ ] Preview sample posts before generating
- [ ] Package comparison table
- [ ] Payment integration (Stripe/Phajay)
- [ ] Referral program
- [ ] Analytics dashboard

---

## 📊 Expected User Journey Time

- Wizard Completion: 2-3 minutes
- AI Generation: 30-60 seconds
- First Post Approval: 1 minute
- Total Time to Value: ~5 minutes

---

**Total Implementation Time: 6-8 hours**

**Let's build this! 🚀**

