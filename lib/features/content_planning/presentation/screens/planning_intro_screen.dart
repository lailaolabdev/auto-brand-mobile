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
