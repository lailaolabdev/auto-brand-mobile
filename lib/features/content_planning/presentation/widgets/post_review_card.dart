import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../shared/models/post_model.dart';

class PostReviewCard extends StatelessWidget {
  final Post post;
  final int index;
  final VoidCallback onApprove;
  final VoidCallback onRegenerate;
  final VoidCallback? onPublishNow;
  final VoidCallback? onViewHistory;

  const PostReviewCard({
    super.key,
    required this.post,
    required this.index,
    required this.onApprove,
    required this.onRegenerate,
    this.onPublishNow,
    this.onViewHistory,
  });

  bool get _isPosted => post.status == 'posted';
  bool get _isPosting => post.status == 'posting';
  bool get _isFailed => post.status == 'failed';
  
  // Partial success checks
  bool get _isCaptionFailed => post.captionStatus == 'failed';
  bool get _isImageFailed => post.imageStatus == 'failed';
  bool get _isImageFallback => post.imageSource == 'fallback' || 
                                post.imageSource == 'product_image' || 
                                post.imageSource == 'brand_logo';
  bool get _needsImageAttention => _isImageFailed || _isImageFallback;
  bool get _needsRegeneration => _isFailed || _isCaptionFailed;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with status
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: _getStatusColor().withOpacity(0.1),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(12),
                topRight: Radius.circular(12),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Text(
                      'Post ${index + 1}',
                      style: AppTextStyles.bodyMedium.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (post.theme != null) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          _formatTheme(post.theme!),
                          style: AppTextStyles.small.copyWith(
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                _buildStatusBadge(),
              ],
            ),
          ),

          // Content
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Image (if available) with partial success indicator
                if (post.imageUrl != null && post.imageUrl!.isNotEmpty)
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: AspectRatio(
                          aspectRatio: 16 / 9,
                          child: CachedNetworkImage(
                            imageUrl: post.imageUrl!,
                            fit: BoxFit.cover,
                            placeholder: (context, url) => Container(
                              color: AppColors.surface,
                              child: const Center(
                                child: CircularProgressIndicator(),
                              ),
                            ),
                            errorWidget: (context, url, error) => Container(
                              color: AppColors.surface,
                              child: const Center(
                                child: Icon(Icons.image_not_supported, size: 40),
                              ),
                            ),
                          ),
                        ),
                      ),
                      // Image status badge for partial success
                      if (_needsImageAttention)
                        Positioned(
                          top: 8,
                          left: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                            decoration: BoxDecoration(
                              color: _isImageFailed 
                                  ? AppColors.error.withOpacity(0.9)
                                  : AppColors.warning.withOpacity(0.9),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _isImageFailed ? Icons.error_outline : Icons.info_outline,
                                  size: 12,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  _isImageFailed ? 'AI Failed' : post.imageSourceLabel,
                                  style: AppTextStyles.small.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                if (post.imageUrl != null && post.imageUrl!.isNotEmpty)
                  const SizedBox(height: 12),

                // Caption - Show full text with expand option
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
                        'ຂໍ້ຄວາມ:',
                        style: AppTextStyles.small.copyWith(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        post.caption,
                        style: AppTextStyles.body,
                        // Show up to 8 lines to accommodate 4-5 lines + hashtags
                        maxLines: 8,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Schedule time
                Row(
                  children: [
                    Icon(Icons.schedule, size: 16, color: AppColors.textSecondary),
                    const SizedBox(width: 4),
                    Text(
                      DateFormat('MMM d, y • h:mm a').format(post.scheduledTime),
                      style: AppTextStyles.small.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Icon(_getPlatformIcon(), size: 16, color: AppColors.textSecondary),
                    const SizedBox(width: 4),
                    Text(
                      _formatPlatform(post.platformTarget),
                      style: AppTextStyles.small.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),

                // Regeneration count
                if (post.regenerateCount > 0) ...[
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: onViewHistory,
                    child: Row(
                      children: [
                        Icon(Icons.history, size: 14, color: AppColors.primary),
                        const SizedBox(width: 4),
                        Text(
                          'Regenerated ${post.regenerateCount} time${post.regenerateCount > 1 ? 's' : ''}',
                          style: AppTextStyles.small.copyWith(
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Action buttons for PENDING posts
          if (!post.isApproved && !post.isRegenerating && !_isPosted)
            Container(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onRegenerate,
                      icon: const Icon(Icons.refresh, size: 18),
                      label: const Text('Regenerate'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: onApprove,
                      icon: const Icon(Icons.check, size: 18),
                      label: const Text('Approve'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.success,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // Action buttons for APPROVED posts (show Post Now)
          if (post.isApproved && !_isPosted && !_isPosting)
            Container(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onRegenerate,
                      icon: const Icon(Icons.refresh, size: 18),
                      label: const Text('Regenerate'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton.icon(
                      onPressed: onPublishNow,
                      icon: const Icon(Icons.send, size: 18),
                      label: const Text('Post Now'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // Regenerating indicator
          if (post.isRegenerating)
            Container(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Regenerating content...',
                    style: AppTextStyles.body.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),

          // Posting indicator
          if (_isPosting)
            Container(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Publishing to ${post.platformTarget}...',
                    style: AppTextStyles.body.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),

          // Posted success indicator
          if (_isPosted)
            Container(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.success.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.check_circle, size: 18, color: AppColors.success),
                    const SizedBox(width: 8),
                    Text(
                      'Successfully posted to ${_formatPlatform(post.platformTarget)}',
                      style: AppTextStyles.body.copyWith(
                        color: AppColors.success,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge() {
    Color color;
    String text;
    IconData icon;

    if (_isPosted) {
      color = AppColors.success;
      text = 'Posted ✓';
      icon = Icons.check_circle;
    } else if (_isPosting) {
      color = AppColors.warning;
      text = 'Posting...';
      icon = Icons.upload;
    } else if (_needsRegeneration) {
      color = AppColors.error;
      text = 'Generation Failed';
      icon = Icons.error_outline;
    } else {
      switch (post.approvalStatus) {
        case 'approved':
          color = AppColors.success;
          text = 'Approved';
          icon = Icons.check_circle;
          break;
        case 'regenerating':
          color = AppColors.warning;
          text = 'Regenerating';
          icon = Icons.sync;
          break;
        case 'rejected':
          color = AppColors.error;
          text = 'Rejected';
          icon = Icons.cancel;
          break;
        default:
          color = AppColors.textSecondary;
          text = 'Pending';
          icon = Icons.pending;
      }
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            text,
            style: AppTextStyles.small.copyWith(
              color: color,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Color _getStatusColor() {
    if (_isPosted) return AppColors.success;
    if (_needsRegeneration) return AppColors.error;
    
    switch (post.approvalStatus) {
      case 'approved':
        return AppColors.success;
      case 'regenerating':
        return AppColors.warning;
      case 'rejected':
        return AppColors.error;
      default:
        return AppColors.surface;
    }
  }

  IconData _getPlatformIcon() {
    switch (post.platformTarget.toLowerCase()) {
      case 'facebook':
        return Icons.facebook;
      case 'instagram':
        return Icons.camera_alt;
      case 'tiktok':
        return Icons.music_note;
      default:
        return Icons.public;
    }
  }

  String _formatPlatform(String platform) {
    return platform[0].toUpperCase() + platform.substring(1);
  }

  String _formatTheme(String theme) {
    return theme.replaceAll('_', ' ').split(' ').map((word) =>
      word.isNotEmpty ? word[0].toUpperCase() + word.substring(1) : ''
    ).join(' ');
  }
}
