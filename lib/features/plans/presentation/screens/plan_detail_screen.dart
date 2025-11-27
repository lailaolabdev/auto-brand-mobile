import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/models/content_plan_model.dart';

class PlanDetailScreen extends StatelessWidget {
  final ContentPlanModel plan;

  const PlanDetailScreen({
    super.key,
    required this.plan,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: const Text('Plan Details'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Plan Name
            Row(
              children: [
                Text(plan.statusIcon, style: const TextStyle(fontSize: 32)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(plan.name, style: AppTextStyles.h1),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Overview Card
            _buildCard(
              icon: Icons.info_outline,
              title: 'Overview',
              children: [
                _buildInfoRow(
                  '📅',
                  'Duration',
                  plan.dateRange,
                ),
                _buildInfoRow(
                  '📝',
                  'Posts',
                  '${plan.postsCount} posts',
                ),
                _buildInfoRow(
                  '⏱️',
                  'Status',
                  plan.statusLabel,
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Goals Card
            if (plan.goals.isNotEmpty)
              _buildCard(
                icon: Icons.flag_outlined,
                title: 'Goals',
                children: plan.goalTitles
                    .map((goal) => _buildListItem(goal))
                    .toList(),
              ),
            if (plan.goals.isNotEmpty) const SizedBox(height: 16),

            // Themes Card
            if (plan.contentThemes.isNotEmpty)
              _buildCard(
                icon: Icons.palette_outlined,
                title: 'Content Themes',
                children: plan.themeTitles
                    .map((theme) => _buildListItem(theme))
                    .toList(),
              ),
            if (plan.contentThemes.isNotEmpty) const SizedBox(height: 16),

            // Target Audience
            if (plan.targetAudience.isNotEmpty)
              _buildCard(
                icon: Icons.people_outline,
                title: 'Target Audience',
                children: [
                  Text(
                    plan.targetAudience,
                    style: AppTextStyles.body,
                  ),
                ],
              ),
            const SizedBox(height: 32),

            // Actions
            ElevatedButton(
              onPressed: () => context.go('/calendar'),
              child: const Text('View Posts in Calendar'),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => context.go('/content-planning/intro'),
              child: const Text('Create Another Plan'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCard({
    required IconData icon,
    required String title,
    required List<Widget> children,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: AppColors.primary, size: 24),
                const SizedBox(width: 12),
                Text(
                  title,
                  style: AppTextStyles.h3,
                ),
              ],
            ),
            const SizedBox(height: 16),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String emoji, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 20)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: AppTextStyles.body.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Text(
            value,
            style: AppTextStyles.bodyMedium.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildListItem(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(Icons.check_circle, size: 18, color: AppColors.success),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: AppTextStyles.body),
          ),
        ],
      ),
    );
  }
}

