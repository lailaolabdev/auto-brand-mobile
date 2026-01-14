import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../shared/models/post_model.dart';

/// Instagram-style post card for content feed
/// Features: large image, caption below, action buttons, status badge
class InstagramPostCard extends StatefulWidget {
  final Post post;
  final VoidCallback onTap;
  final VoidCallback? onApprove;
  final VoidCallback? onEdit;
  final VoidCallback? onShare;
  final bool isApproving;

  const InstagramPostCard({
    super.key,
    required this.post,
    required this.onTap,
    this.onApprove,
    this.onEdit,
    this.onShare,
    this.isApproving = false,
  });

  @override
  State<InstagramPostCard> createState() => _InstagramPostCardState();
}

class _InstagramPostCardState extends State<InstagramPostCard>
    with SingleTickerProviderStateMixin {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header with status and platform
            _buildHeader(),

            // Main image
            _buildImageSection(),

            // Action buttons row
            _buildActionBar(),

            // Caption section
            _buildCaptionSection(),

            // Footer with schedule info
            _buildFooter(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final statusColor = _getStatusColor(widget.post.status);
    final statusLabel = _getStatusLabel(widget.post.status);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Colors.grey.shade100),
        ),
      ),
      child: Row(
        children: [
          // Platform icon
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              gradient: _getPlatformGradient(widget.post.platformTarget),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              _getPlatformIcon(widget.post.platformTarget),
              color: Colors.white,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          // Platform name and post type
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _capitalize(widget.post.platformTarget),
                  style: AppTextStyles.bodyMedium.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  (widget.post.theme?.isNotEmpty ?? false)
                      ? _capitalize(widget.post.theme!.replaceAll('_', ' '))
                      : 'Social Post',
                  style: AppTextStyles.small.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          // Status badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: statusColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  statusLabel,
                  style: AppTextStyles.small.copyWith(
                    color: statusColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImageSection() {
    return GestureDetector(
      onTap: widget.onTap,
      onDoubleTap: widget.post.status == 'draft' ? widget.onApprove : null,
      child: Stack(
        children: [
          // Main image
          AspectRatio(
            aspectRatio: 1.0, // Square like Instagram
            child: (widget.post.imageUrl != null &&
                    widget.post.imageUrl!.isNotEmpty)
                ? CachedNetworkImage(
                    imageUrl: widget.post.imageUrl!,
                    fit: BoxFit.cover,
                    placeholder: (context, url) => Container(
                      color: Colors.grey.shade100,
                      child: Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primary.withValues(alpha: 0.5),
                          strokeWidth: 2,
                        ),
                      ),
                    ),
                    errorWidget: (context, url, error) => Container(
                      color: Colors.grey.shade100,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.image_not_supported_outlined,
                            size: 48,
                            color: Colors.grey.shade400,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Image unavailable',
                            style: AppTextStyles.small.copyWith(
                              color: Colors.grey.shade500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : Container(
                    color: Colors.grey.shade100,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.add_photo_alternate_outlined,
                          size: 48,
                          color: Colors.grey.shade400,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'No image yet',
                          style: AppTextStyles.small.copyWith(
                            color: Colors.grey.shade500,
                          ),
                        ),
                      ],
                    ),
                  ),
          ),

          // Double-tap hint for drafts
          if (widget.post.status == 'draft')
            Positioned(
              bottom: 12,
              right: 12,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.touch_app,
                      color: Colors.white.withValues(alpha: 0.9),
                      size: 14,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Double-tap to approve',
                      style: AppTextStyles.small.copyWith(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Regeneration count badge
          if (widget.post.regenerateCount > 0)
            Positioned(
              top: 12,
              left: 12,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.history,
                      color: Colors.white,
                      size: 14,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'v${widget.post.regenerateCount + 1}',
                      style: AppTextStyles.small.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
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

  Widget _buildActionBar() {
    final isDraft = widget.post.status == 'draft';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          // Approve button (for drafts)
          if (isDraft) ...[
            _buildActionButton(
              icon: Icons.check_circle_outline,
              activeIcon: Icons.check_circle,
              label: 'Approve',
              isActive: false,
              isLoading: widget.isApproving,
              color: AppColors.success,
              onTap: widget.onApprove,
            ),
            const SizedBox(width: 16),
          ],

          // Edit/Chat button
          _buildActionButton(
            icon: Icons.chat_bubble_outline,
            label: isDraft ? 'Edit with AI' : 'View',
            onTap: widget.onEdit ?? widget.onTap,
          ),
          const SizedBox(width: 16),

          // Copy caption button
          _buildActionButton(
            icon: Icons.copy_outlined,
            label: 'Copy',
            onTap: () {
              Clipboard.setData(ClipboardData(text: widget.post.caption));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Caption copied!'),
                  duration: Duration(seconds: 1),
                ),
              );
            },
          ),

          const Spacer(),

          // More options
          IconButton(
            icon: Icon(Icons.more_horiz, color: AppColors.textSecondary),
            onPressed: () {
              // Show more options menu
              _showOptionsMenu(context);
            },
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    IconData? activeIcon,
    required String label,
    bool isActive = false,
    bool isLoading = false,
    Color? color,
    VoidCallback? onTap,
  }) {
    final buttonColor = color ?? AppColors.textSecondary;

    return InkWell(
      onTap: isLoading ? null : onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isLoading)
              SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: buttonColor,
                ),
              )
            else
              Icon(
                isActive ? (activeIcon ?? icon) : icon,
                color: isActive ? buttonColor : AppColors.textSecondary,
                size: 22,
              ),
            const SizedBox(width: 4),
            Text(
              label,
              style: AppTextStyles.small.copyWith(
                color: isActive ? buttonColor : AppColors.textSecondary,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCaptionSection() {
    final caption = widget.post.caption;
    final showReadMore = caption.length > 120 && !_isExpanded;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedCrossFade(
            firstChild: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: caption.length > 120
                        ? '${caption.substring(0, 120)}...'
                        : caption,
                    style: AppTextStyles.body,
                  ),
                  if (showReadMore)
                    TextSpan(
                      text: ' more',
                      style: AppTextStyles.body.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                ],
              ),
            ),
            secondChild: Text(caption, style: AppTextStyles.body),
            crossFadeState:
                _isExpanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 200),
          ),
          if (caption.length > 120)
            GestureDetector(
              onTap: () => setState(() => _isExpanded = !_isExpanded),
              child: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  _isExpanded ? 'Show less' : '',
                  style: AppTextStyles.small.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFooter() {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Icon(
            Icons.schedule,
            size: 16,
            color: AppColors.textSecondary,
          ),
          const SizedBox(width: 6),
          Text(
            DateFormat('EEE, MMM d • h:mm a').format(widget.post.scheduledTime),
            style: AppTextStyles.small.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const Spacer(),
          if (widget.post.status == 'draft' && widget.post.regenerateCount < 3)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${3 - widget.post.regenerateCount} edits left',
                style: AppTextStyles.small.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w500,
                  fontSize: 11,
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _showOptionsMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.open_in_full),
                title: const Text('View Full Details'),
                onTap: () {
                  Navigator.pop(context);
                  widget.onTap();
                },
              ),
              if (widget.post.status == 'draft') ...[
                ListTile(
                  leading: Icon(Icons.check_circle, color: AppColors.success),
                  title: const Text('Approve Post'),
                  onTap: () {
                    Navigator.pop(context);
                    widget.onApprove?.call();
                  },
                ),
                ListTile(
                  leading: Icon(Icons.chat, color: AppColors.primary),
                  title: const Text('Edit with AI Chat'),
                  onTap: () {
                    Navigator.pop(context);
                    widget.onEdit?.call();
                  },
                ),
              ],
              ListTile(
                leading: const Icon(Icons.copy),
                title: const Text('Copy Caption'),
                onTap: () {
                  Navigator.pop(context);
                  Clipboard.setData(ClipboardData(text: widget.post.caption));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Caption copied!')),
                  );
                },
              ),
              if (widget.onShare != null)
                ListTile(
                  leading: const Icon(Icons.share),
                  title: const Text('Share'),
                  onTap: () {
                    Navigator.pop(context);
                    widget.onShare?.call();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'draft':
        return const Color(0xFFF59E0B); // Amber
      case 'approved':
        return AppColors.primary;
      case 'posted':
        return AppColors.success;
      case 'failed':
        return AppColors.error;
      default:
        return AppColors.textSecondary;
    }
  }

  String _getStatusLabel(String status) {
    switch (status.toLowerCase()) {
      case 'draft':
        return 'Draft';
      case 'approved':
        return 'Ready';
      case 'posted':
        return 'Posted';
      case 'failed':
        return 'Failed';
      default:
        return status;
    }
  }

  IconData _getPlatformIcon(String platform) {
    switch (platform.toLowerCase()) {
      case 'facebook':
        return Icons.facebook;
      case 'instagram':
        return Icons.camera_alt;
      case 'tiktok':
        return Icons.music_note;
      case 'twitter':
      case 'x':
        return Icons.alternate_email;
      default:
        return Icons.share;
    }
  }

  LinearGradient _getPlatformGradient(String platform) {
    switch (platform.toLowerCase()) {
      case 'facebook':
        return const LinearGradient(
          colors: [Color(0xFF1877F2), Color(0xFF0D47A1)],
        );
      case 'instagram':
        return const LinearGradient(
          colors: [Color(0xFFE1306C), Color(0xFFF77737)],
        );
      case 'tiktok':
        return const LinearGradient(
          colors: [Color(0xFF00F2EA), Color(0xFFFF0050)],
        );
      default:
        return LinearGradient(
          colors: [AppColors.primary, AppColors.primary.withValues(alpha: 0.8)],
        );
    }
  }

  String _capitalize(String text) {
    if (text.isEmpty) return text;
    return text[0].toUpperCase() + text.substring(1);
  }
}
