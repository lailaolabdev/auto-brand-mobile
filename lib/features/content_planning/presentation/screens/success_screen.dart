import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';

class SuccessScreen extends StatelessWidget {
  final int postsGenerated;
  final String packageName;
  final String? planId; // Content plan ID for review

  const SuccessScreen({
    super.key,
    required this.postsGenerated,
    required this.packageName,
    this.planId,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        automaticallyImplyLeading: false,
        title: const Text('Success!'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const SizedBox(height: 20),
                    // Success icon
                    Container(
                      width: 120,
                      height: 120,
                      decoration: BoxDecoration(
                        color: AppColors.success.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.check_circle,
                        size: 60,
                        color: AppColors.success,
                      ),
                    ),
                    const SizedBox(height: 24),

                    Text(
                      'Content Plan Ready!',
                      style: AppTextStyles.h1,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),

                    Text(
                      'Your $packageName plan has been created successfully',
                      style: AppTextStyles.body.copyWith(
                        color: AppColors.textSecondary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 32),

                    // Stats card
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            _buildStat(
                                '📊', 'Posts Generated', '$postsGenerated'),
                            const Divider(height: 24),
                            _buildStat(
                                '📅', 'Duration', '$postsGenerated days'),
                            const Divider(height: 24),
                            _buildStat('🎯', 'Status', 'Ready to review'),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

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
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),

            // Fixed bottom buttons
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Primary action: Review Posts
                  if (planId != null)
                    ElevatedButton(
                      onPressed: () => context.push(
                        '/content-planning/review/$planId',
                        extra: {
                          'postsGenerated': postsGenerated,
                          'packageName': packageName,
                        },
                      ),
                      child: const Text('Review & Approve Posts →'),
                    ),
                  if (planId != null) const SizedBox(height: 12),
                  // Secondary action: Dashboard
                  if (planId != null)
                    OutlinedButton(
                      onPressed: () => context.go('/home'),
                      child: const Text('Review Later'),
                    )
                  else
                    ElevatedButton(
                      onPressed: () => context.go('/home'),
                      child: const Text('View Plans Dashboard →'),
                    ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: () => context.go('/content-planning/intro'),
                    child: const Text('Create Another Plan'),
                  ),
                ],
              ),
            ),
          ],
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
