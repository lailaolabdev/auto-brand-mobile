import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../shared/models/post_model.dart';
import 'package:go_router/go_router.dart';

class PostDetailScreen extends StatefulWidget {
  final String postId;

  const PostDetailScreen({super.key, required this.postId});

  @override
  State<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends State<PostDetailScreen> {
  bool _isLoading = true;
  bool _isUpdating = false;
  bool _hasChanges = false;
  Post? _post;
  late TextEditingController _captionController;
  String _originalCaption = '';
  final FocusNode _captionFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _captionController = TextEditingController();
    _captionController.addListener(_onCaptionChanged);
    _loadPost();
  }

  @override
  void dispose() {
    _captionController.removeListener(_onCaptionChanged);
    _captionController.dispose();
    _captionFocusNode.dispose();
    super.dispose();
  }
  
  void _onCaptionChanged() {
    final hasChanges = _captionController.text != _originalCaption;
    if (hasChanges != _hasChanges) {
      setState(() => _hasChanges = hasChanges);
    }
  }

  Future<void> _loadPost() async {
    setState(() => _isLoading = true);

    try {
      final dio = DioClient().dio;
      final response = await dio.get('/posts/${widget.postId}');

      setState(() {
        _post = Post.fromJson(response.data);
        _captionController.text = _post!.caption;
        _originalCaption = _post!.caption;
        _hasChanges = false;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error loading post: $e')));
        Navigator.pop(context);
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _updateCaption() async {
    if (_post == null || !_hasChanges) return;

    setState(() => _isUpdating = true);

    try {
      final dio = DioClient().dio;
      await dio.put(
        '/posts/${widget.postId}',
        data: {'caption': _captionController.text},
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white, size: 20),
                SizedBox(width: 8),
                Text('Caption saved!'),
              ],
            ),
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
          ),
        );
        // Update original caption so hasChanges becomes false
        setState(() {
          _originalCaption = _captionController.text;
          _hasChanges = false;
        });
        _captionFocusNode.unfocus();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Update failed: $e')));
      }
    } finally {
      setState(() => _isUpdating = false);
    }
  }
  
  void _cancelEditing() {
    setState(() {
      _captionController.text = _originalCaption;
      _hasChanges = false;
    });
    _captionFocusNode.unfocus();
  }

  Future<void> _approvePost() async {
    if (_post == null) return;

    setState(() => _isUpdating = true);

    try {
      final dio = DioClient().dio;
      // Use PATCH method - backend expects PATCH /:id/approve
      await dio.patch('/posts/${widget.postId}/approve');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white, size: 20),
                SizedBox(width: 8),
                Text('Post approved! Ready to publish.'),
              ],
            ),
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
        // Reload post to show updated status and Post Now button
        _loadPost();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Approval failed: $e')));
      }
    } finally {
      setState(() => _isUpdating = false);
    }
  }
  
  Future<void> _publishNow() async {
    if (_post == null) return;

    setState(() => _isUpdating = true);

    try {
      final dio = DioClient().dio;
      await dio.post('/posts/${widget.postId}/publish-now');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white, size: 20),
                SizedBox(width: 8),
                Text('Post published successfully!'),
              ],
            ),
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
        // Reload post to show updated status
        _loadPost();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Publish failed: $e')));
      }
    } finally {
      setState(() => _isUpdating = false);
    }
  }

  void _openChatForRegeneration() {
    if (_post == null) return;

    // Navigate to the chat screen for regeneration
    context.push('/post/${widget.postId}/chat').then((_) {
      // Reload post when returning from chat screen
      _loadPost();
    });
  }
  
  void _openVersions() {
    if (_post == null) return;
    
    // Navigate to versions screen
    context.push('/post/${widget.postId}/versions').then((_) {
      // Reload post when returning
      _loadPost();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading || _post == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: const Text('Post Details'),
        actions: [
          // Show status chip
          Container(
            margin: const EdgeInsets.only(right: 12),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: _getStatusColor(_post!.status).withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              _post!.status.capitalize(),
              style: AppTextStyles.small.copyWith(
                color: _getStatusColor(_post!.status),
                fontWeight: FontWeight.w600,
              ),
            ),
            ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Image
            if (_post!.imageUrl != null && _post!.imageUrl!.isNotEmpty)
              CachedNetworkImage(
                imageUrl: _post!.imageUrl!,
                height: 300,
                fit: BoxFit.cover,
                placeholder: (context, url) => Container(
                  height: 300,
                  color: AppColors.surface,
                  child: const Center(child: CircularProgressIndicator()),
                ),
                errorWidget: (context, url, error) => Container(
                  height: 300,
                  color: AppColors.surface,
                  child: Icon(
                    Icons.error,
                    color: AppColors.error,
                    size: 48,
                  ),
                ),
              )
            else
              Container(
                height: 300,
                color: AppColors.surface,
                child: Icon(
                  Icons.image,
                  size: 64,
                  color: AppColors.textSecondary,
                ),
              ),

            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Compact single-line info bar
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.divider.withValues(alpha: 0.5)),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.schedule,
                          size: 16,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            DateFormat('MMM d, yyyy • h:mm a').format(_post!.scheduledTime),
                            style: AppTextStyles.small.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: _getPlatformColor(_post!.platformTarget).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            _post!.platformTarget.toUpperCase(),
                            style: AppTextStyles.small.copyWith(
                              fontWeight: FontWeight.w600,
                              color: _getPlatformColor(_post!.platformTarget),
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Caption Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Caption', style: AppTextStyles.caption),
                      if (_post!.status == 'pending' || _post!.status == 'draft')
                        Text(
                          'Tap to edit',
                          style: AppTextStyles.small.copyWith(
                            color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Single outline caption box (no double border)
                  (_post!.status == 'pending' || _post!.status == 'draft')
                      ? TextField(
                          controller: _captionController,
                          focusNode: _captionFocusNode,
                          maxLines: null,
                          minLines: 1,
                          style: AppTextStyles.body,
                          decoration: InputDecoration(
                            hintText: 'Tap to edit caption...',
                            hintStyle: AppTextStyles.body.copyWith(
                              color: AppColors.textSecondary,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide(color: AppColors.divider),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide(
                                color: _hasChanges ? AppColors.warning : AppColors.divider,
                                width: _hasChanges ? 2 : 1,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide(color: AppColors.primary, width: 2),
                            ),
                            filled: true,
                            fillColor: AppColors.background,
                            contentPadding: const EdgeInsets.all(12),
                          ),
                          onTap: () {
                            // Focus the text field for editing
                            _captionFocusNode.requestFocus();
                          },
                        )
                      : Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.divider),
                          ),
                          child: Text(_post!.caption, style: AppTextStyles.body),
                        ),
                  
                  // Save/Cancel buttons - only show when there are changes
                  if (_hasChanges) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _isUpdating ? null : _cancelEditing,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.textSecondary,
                            ),
                            child: const Text('Cancel'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: ElevatedButton.icon(
                            onPressed: _isUpdating ? null : _updateCaption,
                            icon: _isUpdating
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.save, size: 18),
                            label: const Text('Save Changes'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.success,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 20),

                  // Actions (for draft, pending, AND approved posts - until posted)
                  if (_post!.status != 'posted') ...[
                    // Main action buttons - horizontal layout
                    Row(
                      children: [
                        // Left side: Edit with AI Chat button
                        if (_post!.regenerateCount < 3)
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _isUpdating ? null : _openChatForRegeneration,
                              icon: const Icon(Icons.chat_outlined, size: 18),
                              label: Text(
                                _post!.regenerateCount > 0
                                    ? 'AI Chat (${3 - _post!.regenerateCount})'
                                    : 'Edit with AI',
                                style: const TextStyle(fontSize: 13),
                              ),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              ),
                            ),
                          ),
                        if (_post!.regenerateCount < 3) const SizedBox(width: 8),
                        
                        // Right side: Primary action button
                        Expanded(
                          flex: _post!.regenerateCount < 3 ? 1 : 2,
                          child: _post!.status == 'approved'
                              // Post Now button for approved posts
                              ? ElevatedButton.icon(
                                  onPressed: _isUpdating ? null : _publishNow,
                                  icon: _isUpdating
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Icon(Icons.send, size: 18),
                                  label: const Text('Post Now'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primary,
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                  ),
                                )
                              // Approve button for draft/pending posts
                              : ElevatedButton.icon(
                                  onPressed: _isUpdating ? null : _approvePost,
                                  icon: _isUpdating
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Icon(Icons.check_circle, size: 18),
                                  label: const Text('Approve'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.success,
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                  ),
                                ),
                        ),
                      ],
                    ),
                    
                    // Regeneration count info (compact)
                    if (_post!.regenerateCount > 0) ...[
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _post!.regenerateCount >= 3 ? Icons.block : Icons.history,
                            size: 14,
                            color: _post!.regenerateCount >= 3
                                ? AppColors.error
                                : AppColors.textSecondary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _post!.regenerateCount >= 3
                                ? 'Max regenerations (3/3)'
                                : '${3 - _post!.regenerateCount}/3 remaining',
                            style: AppTextStyles.small.copyWith(
                              color: _post!.regenerateCount >= 3
                                  ? AppColors.error
                                  : AppColors.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                          const Spacer(),
                          // View versions link
                          TextButton(
                            onPressed: _openVersions,
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(0, 0),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Text(
                              'View Versions',
                              style: AppTextStyles.small.copyWith(
                                color: AppColors.primary,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    
                    // Max regenerations warning
                    if (_post!.regenerateCount >= 3)
                      Container(
                        margin: const EdgeInsets.only(top: 12),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.error.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.info_outline, color: AppColors.error, size: 16),
                            const SizedBox(width: 6),
                            Text(
                              'Max regenerations reached',
                              style: AppTextStyles.small.copyWith(
                                color: AppColors.error,
                                fontSize: 12,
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
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'draft':
        return AppColors.warning;
      case 'approved':
        return AppColors.success;
      case 'posted':
        return AppColors.primary;
      default:
        return AppColors.textSecondary;
    }
  }
  
  Color _getPlatformColor(String platform) {
    switch (platform.toLowerCase()) {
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
}

extension StringExtension on String {
  String capitalize() {
    return "${this[0].toUpperCase()}${substring(1)}";
  }
}
