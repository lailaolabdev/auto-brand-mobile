import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../shared/models/post_model.dart';
import '../../data/repositories/post_review_repository.dart';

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
  bool _isRetryingImage = false;
  
  // Social connection state
  bool _isCheckingConnection = true;
  bool _hasConnectedPage = false;
  String? _connectedPageName;

  @override
  void initState() {
    super.initState();
    _post = widget.initialPost;
    _checkSocialConnection();
  }
  
  /// Check if the brand has a connected social page for posting
  Future<void> _checkSocialConnection() async {
    setState(() => _isCheckingConnection = true);
    
    try {
      final dio = DioClient().dio;
      final response = await dio.get('/brands/current/social/pages');
      final pages = response.data['data'] as List? ?? [];
      
      // Find a connected page for the post's platform
      final platform = _post.platformTarget.toLowerCase();
      final connectedPages = pages.where((p) => 
        (p['platform'] as String?)?.toLowerCase() == platform
      ).toList();
      
      setState(() {
        _hasConnectedPage = connectedPages.isNotEmpty;
        _connectedPageName = connectedPages.isNotEmpty 
            ? connectedPages.first['page_name'] as String?
            : null;
        _isCheckingConnection = false;
      });
    } catch (e) {
      // If error checking, assume no connection
      setState(() {
        _hasConnectedPage = false;
        _isCheckingConnection = false;
      });
    }
  }

  bool get _isPending => _post.approvalStatus == 'pending';
  bool get _isApproved => _post.approvalStatus == 'approved';
  bool get _isPosted => _post.status == 'posted';
  bool get _isPosting => _post.status == 'posting';
  bool get _isFailed => _post.status == 'failed';
  bool get _isRegenerating => _post.approvalStatus == 'regenerating';
  
  // Partial success checks
  bool get _isCaptionFailed => _post.captionStatus == 'failed';
  bool get _isImageFailed => _post.imageStatus == 'failed';
  bool get _isImageFallback => _post.imageSource == 'fallback' || 
                                _post.imageSource == 'product_image' || 
                                _post.imageSource == 'brand_logo';
  bool get _needsImageAttention => _isImageFailed || _isImageFallback;
  bool get _needsRegeneration => _isFailed || _isCaptionFailed;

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
    // Check if there's a connected page first
    if (!_hasConnectedPage) {
      _showConnectPageDialog();
      return;
    }
    
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Post Now?'),
        content: Text(
          'This will publish to ${_connectedPageName ?? _post.platformTarget} immediately.',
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
  
  /// Show dialog to prompt user to connect a social page
  void _showConnectPageDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(
              _getPlatformIcon(),
              color: _getPlatformColor(),
              size: 28,
            ),
            const SizedBox(width: 12),
            const Expanded(child: Text('Connect Facebook Page')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'To post to ${_post.platformTarget.toUpperCase()}, you need to connect a page first.',
              style: AppTextStyles.body,
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: AppColors.primary, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Go to Settings → Connect Accounts to link your Facebook page.',
                      style: AppTextStyles.small.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Later'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              context.push('/settings/connect-accounts').then((_) {
                // Recheck connection after returning
                _checkSocialConnection();
              });
            },
            icon: const Icon(Icons.link, size: 18),
            label: const Text('Connect Now'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }
  
  Color _getPlatformColor() {
    switch (_post.platformTarget.toLowerCase()) {
      case 'facebook':
        return const Color(0xFF1877F2);
      case 'instagram':
        return const Color(0xFFE4405F);
      case 'tiktok':
        return Colors.black;
      default:
        return AppColors.primary;
    }
  }

  Future<void> _handleRegenerate() async {
    // Navigate to chat-based regeneration screen
    final result = await context.push<bool>('/post/${_post.id}/chat');
    
    // If chat screen returned true, the post was updated
    if (result == true && mounted) {
      // Reload the post to get latest changes
      try {
        final response = await _repository.getPostsForPlan(_post.contentPlanId ?? '');
        final updatedPost = response.posts.firstWhere(
          (p) => p.id == _post.id,
          orElse: () => _post,
        );
        setState(() {
          _post = updatedPost;
        });
        widget.onPostUpdated?.call(_post);
      } catch (e) {
        // Ignore errors, just keep current post state
      }
    }
  }

  /// Retry image generation (quick action without feedback)
  Future<void> _handleRetryImage() async {
    setState(() => _isRetryingImage = true);

    try {
      final response = await _repository.retryImageGeneration(_post.id);
      setState(() {
        _post = response.post;
        _isRetryingImage = false;
      });
      widget.onPostUpdated?.call(_post);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.white),
                const SizedBox(width: 8),
                const Expanded(child: Text('Image generated successfully!')),
              ],
            ),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      setState(() => _isRetryingImage = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Image generation failed: ${e.toString()}'),
            backgroundColor: AppColors.error,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    }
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
                  // Image Section with Partial Success Status
                  Stack(
                    children: [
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
                      
                      // Image Source Badge (shows if not AI generated)
                      if (_needsImageAttention && _post.imageUrl != null)
                        Positioned(
                          top: 8,
                          left: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
                                  size: 14,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  _isImageFailed ? 'AI Failed' : _post.imageSourceLabel,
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
                  
                  // Caption Generation Failed Banner
                  if (_needsRegeneration && !_isPosted)
                    _buildCaptionFailedBanner(),

                  // Image Generation Warning Banner
                  if (_needsImageAttention && !_isPosted && !_needsRegeneration)
                    _buildImageWarningBanner(),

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

  /// Build error banner for failed content generation
  /// Shows when both text and image generation failed
  Widget _buildCaptionFailedBanner() {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.error.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.error.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.error_outline,
                color: AppColors.error,
                size: 24,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '⚠️ Content Generation Failed',
                  style: AppTextStyles.bodyMedium.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.error,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _post.errorMessage ?? 'The AI could not generate content for this post. This may be due to API limits or content restrictions.',
            style: AppTextStyles.body.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _isLoading ? null : () => _handleRegenerate(),
              icon: _isLoading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.refresh, size: 18),
              label: Text(_isLoading ? 'Regenerating...' : 'Regenerate Content'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '💡 Click to regenerate both text and image. The AI will try again with your brand and product details.',
            style: AppTextStyles.small.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  /// Build warning banner for image generation issues
  Widget _buildImageWarningBanner() {
    final isError = _isImageFailed;
    final color = isError ? AppColors.error : AppColors.warning;
    
    String title;
    String subtitle;
    
    if (isError) {
      title = '⚠️ AI Image Generation Failed';
      subtitle = _post.imageFailReason ?? 'The AI could not generate an image for this post.';
    } else {
      title = 'ℹ️ Using Fallback Image';
      subtitle = 'This post is using a ${_post.imageSourceLabel.toLowerCase()} instead of AI-generated image.';
    }

    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: AppTextStyles.bodyMedium.copyWith(
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: AppTextStyles.small.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _isRetryingImage ? null : _handleRetryImage,
                  icon: _isRetryingImage 
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh, size: 18),
                  label: Text(_isRetryingImage ? 'Generating...' : 'Retry AI Image'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: color,
                    side: BorderSide(color: color),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextButton.icon(
                  onPressed: () => _handleRegenerate(),
                  icon: const Icon(Icons.edit, size: 18),
                  label: const Text('Custom Request'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '💡 You can still publish with this image, or try generating a new one.',
            style: AppTextStyles.small.copyWith(
              color: AppColors.textSecondary,
              fontStyle: FontStyle.italic,
            ),
          ),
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

  /// Check if the post can still be regenerated
  bool get _canRegenerate => !_isPosted && _post.regenerateCount < 3;
  
  /// Max regenerations allowed
  static const int _maxRegenerations = 3;
  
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
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Regeneration limit info
                  if (_post.regenerateCount > 0)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _canRegenerate ? Icons.refresh : Icons.block,
                            size: 16,
                            color: _canRegenerate ? AppColors.textSecondary : AppColors.error,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _canRegenerate
                                ? '${_maxRegenerations - _post.regenerateCount}/$_maxRegenerations regenerations left'
                                : 'Max regenerations reached',
                            style: AppTextStyles.small.copyWith(
                              color: _canRegenerate ? AppColors.textSecondary : AppColors.error,
                            ),
                          ),
                        ],
                      ),
                    ),
                  Row(
                    children: [
                      // Regenerate button (visible when not posted AND under max limit)
                      if (_canRegenerate)
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _handleRegenerate,
                            icon: const Icon(Icons.chat_outlined, size: 18),
                            label: const Text('Edit with AI'),
                          ),
                        )
                      else
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: null, // Disabled
                            icon: const Icon(Icons.block, size: 18),
                            label: const Text('Max Reached'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.textSecondary,
                            ),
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
                            : _isCheckingConnection
                                ? const Center(
                                    child: SizedBox(
                                      width: 24,
                                      height: 24,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    ),
                                  )
                                : _hasConnectedPage
                                    ? ElevatedButton.icon(
                                        onPressed: _handlePublishNow,
                                        icon: const Icon(Icons.send),
                                        label: const Text('Post Now'),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppColors.primary,
                                        ),
                                      )
                                    : ElevatedButton.icon(
                                        onPressed: _showConnectPageDialog,
                                        icon: const Icon(Icons.link),
                                        label: Text('Connect ${_post.platformTarget.toUpperCase()}'),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: const Color(0xFF1877F2),
                                        ),
                                      ),
                      ),
                    ],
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

