import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';

class SuccessScreen extends StatelessWidget {
  final int postsGenerated;
  final String packageName;

  const SuccessScreen({
    super.key,
    required this.postsGenerated,
    required this.packageName,
  });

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
              // Success animation placeholder
              Container(
                width: 150,
                height: 150,
                decoration: BoxDecoration(
                  color: AppColors.success.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.check_circle,
                  size: 80,
                  color: AppColors.success,
                ),
              ),
              const SizedBox(height: 32),

              Text(
                'Content Plan Ready!',
                style: AppTextStyles.h1,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),

              Text(
                'Your $packageName plan has been created successfully',
                style: AppTextStyles.body.copyWith(
                  color: AppColors.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 48),

              // Stats card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      _buildStat('📊', 'Posts Generated', '$postsGenerated'),
                      const Divider(height: 32),
                      _buildStat('📅', 'Duration',
                          '${(postsGenerated / 30 * 30).round()} days'),
                      const Divider(height: 32),
                      _buildStat('🎯', 'Status', 'Ready to review'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 32),

              // What's next
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.divider),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'What\'s Next?',
                      style: AppTextStyles.bodyMedium.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildStep('1', 'Review posts in your calendar'),
                    _buildStep('2', 'Approve or edit posts'),
                    _buildStep('3', 'Connect social accounts'),
                    _buildStep('4', 'We\'ll publish automatically'),
                  ],
                ),
              ),
              const Spacer(),

              ElevatedButton(
                onPressed: () => context.go('/home'),
                child: const Text('View Calendar'),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => context.go('/content-planning/intro'),
                child: const Text('Plan More Content'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStat(String icon, String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Text(icon, style: const TextStyle(fontSize: 24)),
            const SizedBox(width: 12),
            Text(label, style: AppTextStyles.body),
          ],
        ),
        Text(
          value,
          style: AppTextStyles.bodyMedium.copyWith(
            fontWeight: FontWeight.w600,
            color: AppColors.primary,
          ),
        ),
      ],
    );
  }

  Widget _buildStep(String number, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: AppColors.primary,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                number,
                style: AppTextStyles.small.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text, style: AppTextStyles.body),
          ),
        ],
      ),
    );
  }
}
