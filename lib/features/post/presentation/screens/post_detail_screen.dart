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
  bool _isEditing = false;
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
        _isEditing = false;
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
          _isEditing = false;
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
      _isEditing = false;
    });
    _captionFocusNode.unfocus();
  }

  Future<void> _approvePost() async {
    if (_post == null) return;

    setState(() => _isUpdating = true);

    try {
      final dio = DioClient().dio;
      await dio.post('/posts/${widget.postId}/approve');

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Post approved!')));
        context.pop();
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
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Platform & Scheduled Time Row
                      Container(
                    padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                      color: AppColors.surface,
                          borderRadius: BorderRadius.circular(12),
                        ),
                    child: Row(
                      children: [
                        // Platform Icon
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: _getPlatformColor(_post!.platformTarget).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            _getPlatformIcon(_post!.platformTarget),
                            size: 22,
                            color: _getPlatformColor(_post!.platformTarget),
                          ),
                        ),
                        const SizedBox(width: 12),
                        // Platform & Time Info
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _post!.platformTarget.toUpperCase(),
                                style: AppTextStyles.small.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: _getPlatformColor(_post!.platformTarget),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Row(
                                children: [
                      Icon(
                                    Icons.schedule,
                                    size: 14,
                                    color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                                    DateFormat('MMM d, yyyy • h:mm a').format(_post!.scheduledTime),
                                    style: AppTextStyles.small.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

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

                  // Tappable/Editable Caption Box
                  GestureDetector(
                    onTap: (_post!.status == 'pending' || _post!.status == 'draft') 
                        ? () {
                            setState(() => _isEditing = true);
                            _captionFocusNode.requestFocus();
                          }
                        : null,
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: _isEditing 
                            ? AppColors.surface 
                            : AppColors.surface.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(12),
                        border: _isEditing 
                            ? Border.all(color: AppColors.primary, width: 2)
                            : _hasChanges
                                ? Border.all(color: AppColors.warning, width: 2)
                                : Border.all(color: Colors.transparent),
                      ),
                      child: (_post!.status == 'pending' || _post!.status == 'draft')
                          ? TextField(
                              controller: _captionController,
                              focusNode: _captionFocusNode,
                              maxLines: null,
                              minLines: 4,
                              style: AppTextStyles.body,
                              decoration: InputDecoration(
                                hintText: 'Write your caption...',
                                hintStyle: AppTextStyles.body.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding: EdgeInsets.zero,
                              ),
                              onTap: () {
                                setState(() => _isEditing = true);
                              },
                            )
                          : Text(_post!.caption, style: AppTextStyles.body),
                    ),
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
                  const SizedBox(height: 24),

                  // Actions (for draft, pending, AND approved posts - until posted)
                  if (_post!.status != 'posted') ...[
                    // Approve button - only for draft/pending
                    if (_post!.status == 'draft' || _post!.status == 'pending') ...[
                    ElevatedButton.icon(
                      onPressed: _isUpdating ? null : _approvePost,
                      icon: _isUpdating
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation(
                                  Colors.white,
                                ),
                              ),
                            )
                          : const Icon(Icons.check_circle),
                      label: const Text('Approve & Schedule'),
                    ),
                    const SizedBox(height: 12),
                    ],
                    
                    // Regeneration info (show for all non-posted)
                    if (_post!.regenerateCount > 0)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              _post!.regenerateCount >= 3 ? Icons.block : Icons.history,
                              size: 16,
                              color: _post!.regenerateCount >= 3
                                  ? AppColors.error
                                  : AppColors.textSecondary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _post!.regenerateCount >= 3
                                  ? 'Max regenerations reached (3/3)'
                                  : '${3 - _post!.regenerateCount} of 3 regenerations remaining',
                              style: AppTextStyles.small.copyWith(
                                color: _post!.regenerateCount >= 3
                                    ? AppColors.error
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    
                    // Regenerate button (only if under limit - works for approved too!)
                    if (_post!.regenerateCount < 3)
                    OutlinedButton.icon(
                        onPressed: _isUpdating ? null : _openChatForRegeneration,
                        icon: const Icon(Icons.chat_outlined),
                        label: Text(
                          _post!.regenerateCount > 0
                              ? 'Edit with AI Chat (${3 - _post!.regenerateCount} left)'
                              : 'Edit with AI Chat',
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.error.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.block, color: AppColors.error, size: 18),
                            const SizedBox(width: 8),
                            Text(
                              'Max regenerations reached',
                              style: AppTextStyles.body.copyWith(
                                color: AppColors.error,
                              ),
                            ),
                          ],
                        ),
                      ),
                    
                    // View all versions button
                    if (_post!.regenerateCount > 0) ...[
                      const SizedBox(height: 12),
                      TextButton.icon(
                        onPressed: _openVersions,
                        icon: const Icon(Icons.layers_outlined),
                        label: const Text('View All Versions'),
                      ),
                    ],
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

  IconData _getPlatformIcon(String platform) {
    switch (platform.toLowerCase()) {
      case 'facebook':
        return Icons.facebook;
      case 'instagram':
        return Icons.camera_alt;
      case 'tiktok':
        return Icons.music_note;
      default:
        return Icons.share;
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
