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
  Post? _post;
  late TextEditingController _captionController;

  @override
  void initState() {
    super.initState();
    _captionController = TextEditingController();
    _loadPost();
  }

  @override
  void dispose() {
    _captionController.dispose();
    super.dispose();
  }

  Future<void> _loadPost() async {
    setState(() => _isLoading = true);

    try {
      final dio = DioClient().dio;
      final response = await dio.get('/posts/${widget.postId}');

      setState(() {
        _post = Post.fromJson(response.data);
        _captionController.text = _post!.caption;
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
    if (_post == null) return;

    setState(() => _isUpdating = true);

    try {
      final dio = DioClient().dio;
      await dio.put(
        '/posts/${widget.postId}',
        data: {'caption': _captionController.text},
      );

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Caption updated')));
        await _loadPost();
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
          if (_post!.status == 'draft')
            TextButton(
              onPressed: _isUpdating ? null : _updateCaption,
              child: const Text('Save'),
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
                  // Status & Platform
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _getStatusColor(
                            _post!.status,
                          ).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _post!.status.toUpperCase(),
                          style: AppTextStyles.small.copyWith(
                            color: _getStatusColor(_post!.status),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        _getPlatformIcon(_post!.platformTarget),
                        size: 20,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _post!.platformTarget.capitalize(),
                        style: AppTextStyles.body,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Scheduled Time
                  Row(
                    children: [
                      Icon(
                        Icons.schedule,
                        size: 20,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        DateFormat(
                          'EEEE, MMM d, yyyy • HH:mm',
                        ).format(_post!.scheduledTime),
                        style: AppTextStyles.body.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Caption
                  Text('Caption', style: AppTextStyles.caption),
                  const SizedBox(height: 8),

                  if (_post!.status == 'draft')
                    TextFormField(
                      controller: _captionController,
                      maxLines: 5,
                      decoration: const InputDecoration(
                        hintText: 'Edit your caption...',
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(_post!.caption, style: AppTextStyles.body),
                    ),
                  const SizedBox(height: 24),

                  // Actions (only for draft posts)
                  if (_post!.status == 'draft') ...[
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
                    
                    // Regeneration info
                    if (_post!.regenerateCount > 0)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.history,
                              size: 16,
                              color: AppColors.textSecondary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Regenerated ${_post!.regenerateCount}/3 times',
                              style: AppTextStyles.small.copyWith(
                                color: _post!.regenerateCount >= 3
                                    ? AppColors.error
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    
                    // Regenerate button (only if under limit)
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
}

extension StringExtension on String {
  String capitalize() {
    return "${this[0].toUpperCase()}${substring(1)}";
  }
}
