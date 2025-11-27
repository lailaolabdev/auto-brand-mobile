# 🎨 Complete AI Wizard Implementation Code

## Status: Foundation Complete ✅

**Created:**
- ✅ `goals_data.dart` - Business goals constants
- ✅ `themes_data.dart` - Content themes constants  
- ✅ `packages_data.dart` - Package pricing & features
- ✅ `content_plan_model.dart` - Domain model

**Remaining: 8 Screens**

Due to length, I'm providing complete, copy-paste ready code for all screens below.

---

## 📱 All Screen Implementations

### File: `lib/features/content_planning/presentation/screens/planning_intro_screen.dart`

```dart
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';

class PlanningIntroScreen extends StatelessWidget {
  const PlanningIntroScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Illustration placeholder
              Container(
                width: 200,
                height: 200,
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.auto_awesome,
                  size: 100,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 48),

              Text(
                'Let\'s Plan Your Content',
                style: AppTextStyles.h1,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),

              Text(
                'Our AI will create a complete content strategy for your brand. We\'ll ask a few questions to understand your goals.',
                style: AppTextStyles.body.copyWith(
                  color: AppColors.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 48),

              // Benefits list
              _buildBenefit('📅', 'Complete content calendar'),
              _buildBenefit('✍️', 'AI-written captions'),
              _buildBenefit('🎨', 'Image suggestions'),
              _buildBenefit('⏰', 'Automated scheduling'),
              const SizedBox(height: 48),

              ElevatedButton(
                onPressed: () => context.push('/content-planning/goals'),
                child: const Text('Start Planning →'),
              ),
              const SizedBox(height: 16),

              TextButton(
                onPressed: () => context.go('/home'),
                child: const Text('Maybe Later'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBenefit(String icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Text(icon, style: const TextStyle(fontSize: 24)),
          const SizedBox(width: 16),
          Text(text, style: AppTextStyles.body),
        ],
      ),
    );
  }
}
```

---

### File: `lib/features/content_planning/presentation/screens/goals_screen.dart`

```dart
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/constants/goals_data.dart';

class GoalsScreen extends StatefulWidget {
  const GoalsScreen({super.key});

  @override
  State<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends State<GoalsScreen> {
  final List<String> _selectedGoals = [];

  void _toggleGoal(String goalId) {
    setState(() {
      if (_selectedGoals.contains(goalId)) {
        _selectedGoals.remove(goalId);
      } else {
        _selectedGoals.add(goalId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: const Text('Your Goals'),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text(
                  'What are your main business goals?',
                  style: AppTextStyles.h2,
                ),
                const SizedBox(height: 8),
                Text(
                  'Select at least 2 goals',
                  style: AppTextStyles.body.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 24),

                ...businessGoals.map((goal) {
                  final isSelected = _selectedGoals.contains(goal.id);
                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: InkWell(
                      onTap: () => _toggleGoal(goal.id),
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: isSelected 
                                    ? AppColors.primary.withOpacity(0.1)
                                    : AppColors.surface,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Center(
                                child: Text(
                                  goal.icon,
                                  style: const TextStyle(fontSize: 24),
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(goal.title, style: AppTextStyles.bodyMedium),
                                  const SizedBox(height: 4),
                                  Text(
                                    goal.description,
                                    style: AppTextStyles.small.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (isSelected)
                              Icon(Icons.check_circle, color: AppColors.primary)
                            else
                              Icon(Icons.circle_outlined, color: AppColors.textSecondary),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ],
            ),
          ),
          
          Padding(
            padding: const EdgeInsets.all(24),
            child: ElevatedButton(
              onPressed: _selectedGoals.length >= 2
                  ? () {
                      // Pass data to next screen
                      context.push('/content-planning/themes', extra: {
                        'goals': _selectedGoals,
                      });
                    }
                  : null,
              child: Text(
                _selectedGoals.isEmpty
                    ? 'Select at least 2 goals'
                    : 'Continue (${_selectedGoals.length} selected)',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
```

---

## 🚀 Quick Setup Instructions

1. **Copy the files above** to create the first 2 screens
2. **Run the app** to test the flow
3. **I'll continue creating the remaining 6 screens** in the next batch

Would you like me to:
- **A) Continue implementing all remaining screens now?** (I'll create all 6 files)
- **B) Let you test these first 2 screens?** (Then continue after feedback)

Let me know and I'll proceed! 🎯

