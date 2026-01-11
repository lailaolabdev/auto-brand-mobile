import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../shared/models/post_model.dart';
import '../../data/repositories/post_review_repository.dart';
import '../widgets/regeneration_feedback_sheet.dart';

class PostDetailScreen extends StatefulWidget {
  final Post initialPost;
  final Function(Post updatedPost)? onPostUpdated;

  const PostDetailScreen({
    super.key,
    required this.initialPost,
    this.onPostUpdated,
  });

  @override
  State<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends State<PostDetailScreen> {
  final _repository = PostReviewRepository();
  late Post _post;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _post = widget.initialPost;
  }

  bool get _isPending => _post.approvalStatus == 'pending';
  bool get _isApproved => _post.approvalStatus == 'approved';
  bool get _isPosted => _post.status == 'posted';
  bool get _isPosting => _post.status == 'posting';
  bool get _isRegenerating => _post.approvalStatus == 'regenerating';

  Future<void> _handleApprove() async {
    setState(() => _isLoading = true);

    try {
      final response = await _repository.approvePost(_post.id);
      setState(() {
        _post = response.post;
        _isLoading = false;
      });
      widget.onPostUpdated?.call(_post);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Post approved! You can now post it.'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to approve: ${e.toString()}'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  Future<void> _handlePublishNow() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Post Now?'),
        content: Text(
          'This will publish to ${_post.platformTarget} immediately.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.success,
            ),
            child: const Text('Post Now'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() {
      _post = _post.copyWith(status: 'posting');
    });

    try {
      final response = await _repository.publishNow(_post.id);
      setState(() {
        _post = response.post;
      });
      widget.onPostUpdated?.call(_post);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.white),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('Successfully posted to ${response.platform}!'),
                ),
              ],
            ),
            backgroundColor: AppColors.success,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      setState(() {
        _post = widget.initialPost; // Revert
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to post: ${e.toString()}'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  Future<void> _handleRegenerate() async {
    await showRegenerationFeedbackSheet(
      context,
      post: _post,
      onSubmit: (feedback, regenerateText, regenerateImage) async {
        Navigator.pop(context);
        setState(() {
          _post = _post.copyWith(approvalStatus: 'regenerating');
        });

        try {
          final response = await _repository.regeneratePost(
            _post.id,
            feedback: feedback,
            regenerateText: regenerateText,
            regenerateImage: regenerateImage,
          );
          setState(() {
            _post = response.post;
          });
          widget.onPostUpdated?.call(_post);

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: const Text('Content regenerated!'),
                backgroundColor: AppColors.success,
              ),
            );
          }
        } catch (e) {
          setState(() {
            _post = widget.initialPost;
          });
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Failed: ${e.toString()}'),
                backgroundColor: AppColors.error,
              ),
            );
          }
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: const Text('Post Details'),
        actions: [
          _buildStatusBadge(),
          const SizedBox(width: 16),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Image
                  if (_post.imageUrl != null && _post.imageUrl!.isNotEmpty)
                    AspectRatio(
                      aspectRatio: 1,
                      child: CachedNetworkImage(
                        imageUrl: _post.imageUrl!,
                        fit: BoxFit.cover,
                        placeholder: (context, url) => Container(
                          color: AppColors.surface,
                          child: const Center(child: CircularProgressIndicator()),
                        ),
                        errorWidget: (context, url, error) => Container(
                          color: AppColors.surface,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.broken_image, size: 48, color: AppColors.textSecondary),
                              const SizedBox(height: 8),
                              Text(
                                'Image not available',
                                style: AppTextStyles.small.copyWith(color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else
                    Container(
                      height: 200,
                      color: AppColors.surface,
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.article, size: 48, color: AppColors.textSecondary),
                            const SizedBox(height: 8),
                            Text(
                              'Text-only post',
                              style: AppTextStyles.small.copyWith(color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ),

                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Platform and schedule info
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              Icon(_getPlatformIcon(), size: 20),
                              const SizedBox(width: 8),
                              Text(
                                _post.platformTarget.toUpperCase(),
                                style: AppTextStyles.bodyMedium.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const Spacer(),
                              Icon(Icons.schedule, size: 16, color: AppColors.textSecondary),
                              const SizedBox(width: 4),
                              Text(
                                DateFormat('MMM d, y • h:mm a').format(_post.scheduledTime),
                                style: AppTextStyles.body.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Caption
                        Text(
                          'Caption',
                          style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.divider),
                          ),
                          child: SelectableText(
                            _post.caption,
                            style: AppTextStyles.body,
                          ),
                        ),

                        // Regeneration count
                        if (_post.regenerateCount > 0) ...[
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Icon(Icons.history, size: 16, color: AppColors.primary),
                              const SizedBox(width: 4),
                              Text(
                                'Regenerated ${_post.regenerateCount} time${_post.regenerateCount > 1 ? 's' : ''}',
                                style: AppTextStyles.small.copyWith(
                                  color: AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                        ],

                        // Posted success message
                        if (_isPosted) ...[
                          const SizedBox(height: 24),
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppColors.success.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.check_circle, color: AppColors.success, size: 32),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Successfully Posted!',
                                        style: AppTextStyles.bodyMedium.copyWith(
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.success,
                                        ),
                                      ),
                                      Text(
                                        'This content is now live on ${_post.platformTarget}',
                                        style: AppTextStyles.small.copyWith(
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Bottom action buttons
          _buildBottomActions(),
        ],
      ),
    );
  }

  Widget _buildStatusBadge() {
    Color color;
    String text;

    if (_isPosted) {
      color = AppColors.success;
      text = 'Posted ✓';
    } else if (_isPosting) {
      color = AppColors.warning;
      text = 'Posting...';
    } else if (_isRegenerating) {
      color = AppColors.warning;
      text = 'Regenerating';
    } else if (_isApproved) {
      color = AppColors.success;
      text = 'Approved';
    } else {
      color = AppColors.textSecondary;
      text = 'Pending';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        text,
        style: AppTextStyles.small.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildBottomActions() {
    if (_isPosted) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.background,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        child: _isLoading || _isPosting || _isRegenerating
            ? const Center(child: CircularProgressIndicator())
            : Row(
                children: [
                  // Regenerate button (always visible when not posted)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _handleRegenerate,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Regenerate'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Main action button
                  Expanded(
                    flex: 2,
                    child: _isPending
                        ? ElevatedButton.icon(
                            onPressed: _handleApprove,
                            icon: const Icon(Icons.check),
                            label: const Text('Approve'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.success,
                            ),
                          )
                        : ElevatedButton.icon(
                            onPressed: _handlePublishNow,
                            icon: const Icon(Icons.send),
                            label: const Text('Post Now'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                            ),
                          ),
                  ),
                ],
              ),
      ),
    );
  }

  IconData _getPlatformIcon() {
    switch (_post.platformTarget.toLowerCase()) {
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
}

