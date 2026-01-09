import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';

/// Type of setup prompt to show
enum SetupPromptType {
  products,
  logo,
  brandImages,
}

/// Result of the setup prompt
enum SetupPromptResult {
  addNow,
  skip,
  cancel,
}

/// Bottom sheet for prompting users to complete brand setup
class SetupPromptBottomSheet extends StatelessWidget {
  final SetupPromptType type;
  final VoidCallback onAddNow;
  final VoidCallback onSkip;

  const SetupPromptBottomSheet({
    super.key,
    required this.type,
    required this.onAddNow,
    required this.onSkip,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Handle bar
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.divider,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 24),

            // Icon
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: _getIconBackgroundColor(),
                shape: BoxShape.circle,
              ),
              child: Icon(
                _getIcon(),
                size: 40,
                color: _getIconColor(),
              ),
            ),
            const SizedBox(height: 20),

            // Title
            Text(
              _getTitle(),
              style: AppTextStyles.h2,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),

            // Description
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                _getDescription(),
                style: AppTextStyles.body.copyWith(
                  color: AppColors.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 32),

            // Add Now Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: onAddNow,
                icon: Icon(_getActionIcon()),
                label: Text(_getActionText()),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Skip Button
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: onSkip,
                child: Text(
                  _getSkipText(),
                  style: AppTextStyles.body.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ),

            // Hint text for optional items
            if (_isOptional()) ...[
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.lightbulb_outline,
                    size: 16,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _getHintText(),
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  IconData _getIcon() {
    switch (type) {
      case SetupPromptType.products:
        return Icons.inventory_2_outlined;
      case SetupPromptType.logo:
        return Icons.image_outlined;
      case SetupPromptType.brandImages:
        return Icons.person_outline;
    }
  }

  IconData _getActionIcon() {
    switch (type) {
      case SetupPromptType.products:
        return Icons.add_box_outlined;
      case SetupPromptType.logo:
        return Icons.upload_outlined;
      case SetupPromptType.brandImages:
        return Icons.add_photo_alternate_outlined;
    }
  }

  Color _getIconBackgroundColor() {
    switch (type) {
      case SetupPromptType.products:
        return AppColors.primary.withOpacity(0.1);
      case SetupPromptType.logo:
        return Colors.blue.withOpacity(0.1);
      case SetupPromptType.brandImages:
        return Colors.purple.withOpacity(0.1);
    }
  }

  Color _getIconColor() {
    switch (type) {
      case SetupPromptType.products:
        return AppColors.primary;
      case SetupPromptType.logo:
        return Colors.blue;
      case SetupPromptType.brandImages:
        return Colors.purple;
    }
  }

  String _getTitle() {
    switch (type) {
      case SetupPromptType.products:
        return 'Add Your Products';
      case SetupPromptType.logo:
        return 'Add Your Brand Logo';
      case SetupPromptType.brandImages:
        return 'Add Brand Representative';
    }
  }

  String _getDescription() {
    switch (type) {
      case SetupPromptType.products:
        return 'Adding products helps AI generate more realistic and relevant content with actual product images and details.';
      case SetupPromptType.logo:
        return 'Your brand logo helps maintain consistent branding across all generated posts.';
      case SetupPromptType.brandImages:
        return 'Adding photos of people, mascots, or brand ambassadors creates more personalized and engaging content.';
    }
  }

  String _getActionText() {
    switch (type) {
      case SetupPromptType.products:
        return 'Add Products Now';
      case SetupPromptType.logo:
        return 'Add Logo Now';
      case SetupPromptType.brandImages:
        return 'Add Images Now';
    }
  }

  String _getSkipText() {
    switch (type) {
      case SetupPromptType.products:
        return 'Skip for now';
      case SetupPromptType.logo:
        return 'Skip for now';
      case SetupPromptType.brandImages:
        return 'Skip';
    }
  }

  String _getHintText() {
    switch (type) {
      case SetupPromptType.products:
        return 'You can add products later from Settings';
      case SetupPromptType.logo:
        return 'You can add logo later from Settings';
      case SetupPromptType.brandImages:
        return 'This is optional - AI will focus on products';
    }
  }

  bool _isOptional() {
    return type == SetupPromptType.brandImages;
  }

  /// Show the setup prompt as a modal bottom sheet
  static Future<SetupPromptResult?> show(
    BuildContext context,
    SetupPromptType type,
  ) async {
    SetupPromptResult? result;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => SetupPromptBottomSheet(
        type: type,
        onAddNow: () {
          result = SetupPromptResult.addNow;
          Navigator.of(context).pop();
        },
        onSkip: () {
          result = SetupPromptResult.skip;
          Navigator.of(context).pop();
        },
      ),
    );

    return result;
  }
}

