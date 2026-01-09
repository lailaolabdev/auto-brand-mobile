import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/constants/packages_data.dart';
import '../../data/constants/goals_data.dart';
import '../../data/constants/themes_data.dart';

class ReviewConfirmScreen extends StatelessWidget {
  final List<String> selectedProductIds;
  final List<String> goals;
  final List<String> themes;
  final String audience;
  final List<String> times;
  final ContentPackage package;
  final double price;
  final bool isFreeTriel;
  final String currency;
  final String currencySymbol;

  const ReviewConfirmScreen({
    super.key,
    this.selectedProductIds = const [],
    required this.goals,
    required this.themes,
    required this.audience,
    required this.times,
    required this.package,
    this.price = 0,
    this.isFreeTriel = false,
    this.currency = 'LAK',
    this.currencySymbol = '₭',
  });

  String _getGoalTitle(String goalId) {
    try {
      return businessGoals.firstWhere((g) => g.id == goalId).title;
    } catch (e) {
      return goalId;
    }
  }

  String _getThemeTitle(String themeId) {
    try {
      return contentThemes.firstWhere((t) => t.id == themeId).title;
    } catch (e) {
      return themeId;
    }
  }

  String _formatTime(String time) {
    final hour = int.parse(time.split(':')[0]);
    final period = hour >= 12 ? 'PM' : 'AM';
    final displayHour = hour > 12 ? hour - 12 : (hour == 0 ? 12 : hour);
    return '$displayHour:00 $period';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: const Text('Review Plan'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: _buildProgressBar(4, 4),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Plan Summary Card
                  _buildPlanSummaryCard(),
                  const SizedBox(height: 20),

                  // Details sections
                  if (selectedProductIds.isNotEmpty)
                    _buildDetailRow(
                      Icons.inventory_2_outlined,
                      'Products',
                      '${selectedProductIds.length} product${selectedProductIds.length == 1 ? '' : 's'} selected',
                    ),

                  _buildDetailRow(
                    Icons.flag_outlined,
                    'Goals',
                    goals.map(_getGoalTitle).join(', '),
                  ),

                  _buildDetailRow(
                    Icons.palette_outlined,
                    'Content Themes',
                    themes.map(_getThemeTitle).join(', '),
                  ),

                  _buildDetailRow(
                    Icons.schedule_outlined,
                    'Posting Times',
                    times.map(_formatTime).join(' • '),
                  ),

                  const SizedBox(height: 20),

                  // What's included
                  Text(
                    "What's included",
                    style: AppTextStyles.bodyMedium.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...package.features.map((feature) => 
                    _buildFeatureItem(feature)),
                ],
              ),
            ),
          ),

          // Bottom section with pricing and button
          _buildBottomSection(context),
        ],
      ),
    );
  }

  Widget _buildPlanSummaryCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isFreeTriel
              ? [AppColors.success.withOpacity(0.1), AppColors.success.withOpacity(0.05)]
              : [AppColors.primary.withOpacity(0.1), AppColors.primary.withOpacity(0.05)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isFreeTriel 
              ? AppColors.success.withOpacity(0.3) 
              : AppColors.primary.withOpacity(0.3),
        ),
      ),
      child: Column(
        children: [
          if (isFreeTriel)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: AppColors.success,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '🎉 FREE TRIAL',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                package.icon,
                style: const TextStyle(fontSize: 40),
              ),
              const SizedBox(width: 16),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${package.postsCount} Posts',
                    style: AppTextStyles.h1.copyWith(
                      color: isFreeTriel ? AppColors.success : AppColors.primary,
                    ),
                  ),
                  Text(
                    'for ${package.durationDays} days',
                    style: AppTextStyles.body.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              icon,
              color: AppColors.primary,
              size: 18,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
                Text(
                  value,
                  style: AppTextStyles.body,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeatureItem(String feature) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(
            Icons.check_circle,
            size: 18,
            color: AppColors.success,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              feature,
              style: AppTextStyles.body,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomSection(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 10,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Price row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Total',
                  style: AppTextStyles.bodyMedium.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  isFreeTriel ? 'FREE' : package.price,
                  style: AppTextStyles.h2.copyWith(
                    color: isFreeTriel ? AppColors.success : AppColors.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Action button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  if (isFreeTriel) {
                    // Free trial - go directly to generate
                    context.push(
                      '/content-planning/generating',
                      extra: {
                        'selectedProductIds': selectedProductIds,
                        'goals': goals,
                        'themes': themes,
                        'audience': audience,
                        'times': times,
                        'package': package,
                      },
                    );
                  } else {
                    // Paid plan - go to payment
                    context.push(
                      '/content-planning/payment',
                      extra: {
                        'selectedProductIds': selectedProductIds,
                        'goals': goals,
                        'themes': themes,
                        'audience': audience,
                        'times': times,
                        'package': package,
                        'price': price,
                        'currency': currency,
                        'currencySymbol': currencySymbol,
                      },
                    );
                  }
                },
                icon: Icon(isFreeTriel ? Icons.auto_awesome : Icons.payment),
                label: Text(
                  isFreeTriel ? 'Start Free Trial' : 'Continue to Payment',
                ),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  backgroundColor: isFreeTriel ? AppColors.success : AppColors.primary,
                ),
              ),
            ),

            if (isFreeTriel) ...[
              const SizedBox(height: 8),
              Text(
                'No credit card required',
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildProgressBar(int current, int total) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        children: List.generate(total, (index) {
          return Expanded(
            child: Container(
              margin: EdgeInsets.only(right: index < total - 1 ? 8 : 0),
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          );
        }),
      ),
    );
  }
}
