import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../shared/models/post_model.dart';

class RegenerationFeedbackSheet extends StatefulWidget {
  final Post post;
  final Function(String feedback, bool regenerateText, bool regenerateImage) onSubmit;

  const RegenerationFeedbackSheet({
    super.key,
    required this.post,
    required this.onSubmit,
  });

  @override
  State<RegenerationFeedbackSheet> createState() => _RegenerationFeedbackSheetState();
}

class _RegenerationFeedbackSheetState extends State<RegenerationFeedbackSheet> {
  final _feedbackController = TextEditingController();
  bool _regenerateText = true;
  bool _regenerateImage = false;
  bool _isSubmitting = false;

  // Quick feedback suggestions
  final List<String> _suggestions = [
    'Make it more professional',
    'Add more emojis',
    'Make it shorter',
    'Make it more engaging',
    'Include a call-to-action',
    'Make it more casual/friendly',
  ];

  @override
  void dispose() {
    _feedbackController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Handle bar
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.divider,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Title
              Row(
                children: [
                  Icon(Icons.refresh, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Text(
                    'Regenerate Content',
                    style: AppTextStyles.h3,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Tell us what you\'d like to change about this post.',
                style: AppTextStyles.body.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 24),

              // Current caption preview
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.divider),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Current Caption:',
                      style: AppTextStyles.small.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.post.caption,
                      style: AppTextStyles.body,
                      maxLines: 6, // Show 4-5 lines + hashtags
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Quick suggestions
              Text(
                'Quick suggestions:',
                style: AppTextStyles.bodyMedium.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _suggestions.map((suggestion) {
                  return ActionChip(
                    label: Text(suggestion),
                    onPressed: () {
                      _feedbackController.text = suggestion;
                    },
                    backgroundColor: AppColors.surface,
                    labelStyle: AppTextStyles.small,
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),

              // Feedback input
              TextField(
                controller: _feedbackController,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: 'What would you like to change?',
                  hintStyle: AppTextStyles.body.copyWith(
                    color: AppColors.textSecondary,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  filled: true,
                  fillColor: AppColors.surface,
                ),
              ),
              const SizedBox(height: 16),

              // Regeneration options
              Text(
                'What to regenerate:',
                style: AppTextStyles.bodyMedium.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 8),
              CheckboxListTile(
                value: _regenerateText,
                onChanged: (value) {
                  setState(() {
                    _regenerateText = value ?? true;
                  });
                },
                title: const Text('Caption / Text'),
                subtitle: const Text('Regenerate the post text'),
                controlAffinity: ListTileControlAffinity.leading,
                dense: true,
                contentPadding: EdgeInsets.zero,
              ),
              CheckboxListTile(
                value: _regenerateImage,
                onChanged: (value) {
                  setState(() {
                    _regenerateImage = value ?? false;
                  });
                },
                title: const Text('Image'),
                subtitle: const Text('Generate a new image (coming soon)'),
                controlAffinity: ListTileControlAffinity.leading,
                dense: true,
                contentPadding: EdgeInsets.zero,
                enabled: false, // Image regeneration not yet implemented
              ),
              const SizedBox(height: 24),

              // Submit button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isSubmitting || _feedbackController.text.isEmpty
                      ? null
                      : _handleSubmit,
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Regenerate Content'),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _handleSubmit() {
    if (_feedbackController.text.isEmpty) return;
    
    setState(() {
      _isSubmitting = true;
    });

    widget.onSubmit(
      _feedbackController.text,
      _regenerateText,
      _regenerateImage,
    );
  }
}

/// Show the regeneration feedback sheet
Future<void> showRegenerationFeedbackSheet(
  BuildContext context, {
  required Post post,
  required Function(String feedback, bool regenerateText, bool regenerateImage) onSubmit,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) => RegenerationFeedbackSheet(
      post: post,
      onSubmit: onSubmit,
    ),
  );
}

