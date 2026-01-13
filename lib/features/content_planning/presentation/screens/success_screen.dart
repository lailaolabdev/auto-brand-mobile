import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../shared/models/post_model.dart';
import '../../data/repositories/post_review_repository.dart';
import 'post_detail_screen.dart';

// ignore_for_file: unused_import

class SuccessScreen extends StatefulWidget {
  final int postsGenerated;
  final String packageName;
  final String? planId;

  const SuccessScreen({
    super.key,
    required this.postsGenerated,
    required this.packageName,
    this.planId,
  });

  @override
  State<SuccessScreen> createState() => _SuccessScreenState();
}

class _SuccessScreenState extends State<SuccessScreen> {
  final _repository = PostReviewRepository();
  List<Post> _posts = [];
  bool _isLoading = true;
  String? _error;
  int _approvedCount = 0;
  int _postedCount = 0;

  @override
  void initState() {
    super.initState();
    if (widget.planId != null) {
      _loadPosts();
    } else {
      _isLoading = false;
    }
  }

  Future<void> _loadPosts() async {
    try {
      final response = await _repository.getPostsForPlan(widget.planId!);
      setState(() {
        _posts = response.posts;
        _updateCounts();
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  void _updateCounts() {
    _approvedCount = _posts.where((p) => p.approvalStatus == 'approved').length;
    _postedCount = _posts.where((p) => p.status == 'posted').length;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        automaticallyImplyLeading: false,
        title: const Text('Plan Created'),
        actions: [
          IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => context.go('/home'),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // Compact Success Header
                _buildCompactHeader(),

                // Posts List
                Expanded(
                  child: _posts.isEmpty
                      ? _buildEmptyState()
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: _posts.length,
                          itemBuilder: (context, index) {
                            return _buildPostCard(_posts[index], index);
                          },
                        ),
                ),

                // Bottom Actions
                _buildBottomActions(),
              ],
            ),
    );
  }

  Widget _buildCompactHeader() {
    return Container(
      padding: const EdgeInsets.all(16),
      color: AppColors.success.withOpacity(0.1),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.success,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check,
              color: Colors.white,
              size: 28,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Content Plan Ready!',
                  style: AppTextStyles.h3.copyWith(
                    color: AppColors.success,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${widget.packageName} • ${_posts.length} posts',
                  style: AppTextStyles.body.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          // Stats badges
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _buildStatBadge('$_approvedCount approved', AppColors.success),
              const SizedBox(height: 4),
              _buildStatBadge('$_postedCount posted', AppColors.primary),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: AppTextStyles.small.copyWith(
          color: color,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    // Show error if there is one
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 64, color: AppColors.error),
            const SizedBox(height: 16),
            Text(
              'Failed to load posts',
              style: AppTextStyles.body.copyWith(color: AppColors.error),
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: _loadPosts,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }
    
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.pending_actions, size: 64, color: AppColors.textSecondary),
          const SizedBox(height: 16),
          Text(
            'No posts generated yet',
            style: AppTextStyles.body.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildPostCard(Post post, int index) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () => _showPostDetail(post, index),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Thumbnail
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 70,
                  height: 70,
                  child: post.imageUrl != null && post.imageUrl!.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: post.imageUrl!,
                          fit: BoxFit.cover,
                          placeholder: (context, url) => Container(
                            color: AppColors.surface,
                            child: const Icon(Icons.image, size: 24),
                          ),
                          errorWidget: (context, url, error) => Container(
                            color: AppColors.surface,
                            child: const Icon(Icons.broken_image, size: 24),
                          ),
                        )
                      : Container(
                          color: AppColors.surface,
                          child: Icon(
                            Icons.article,
                            size: 32,
                            color: AppColors.textSecondary,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 12),

              // Content
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Caption preview - Show more lines for professional format
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        post.caption,
                        style: AppTextStyles.body,
                        maxLines: 6, // Show 4-5 lines + hashtags
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(height: 8),
                    // Meta info
                    Row(
                      children: [
                        Icon(
                          _getPlatformIcon(post.platformTarget),
                          size: 14,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          DateFormat('MMM d • h:mm a').format(post.scheduledTime),
                          style: AppTextStyles.small.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const Spacer(),
                        _buildStatusBadge(post),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusBadge(Post post) {
    Color color;
    String text;

    if (post.status == 'posted') {
      color = AppColors.success;
      text = 'Posted ✓';
    } else if (post.status == 'posting') {
      color = AppColors.warning;
      text = 'Posting...';
    } else if (post.status == 'failed') {
      color = AppColors.error;
      text = 'Failed';
    } else if (post.approvalStatus == 'approved') {
      color = AppColors.success;
      text = 'Approved';
    } else if (post.approvalStatus == 'regenerating') {
      color = AppColors.warning;
      text = 'Regenerating';
    } else {
      color = AppColors.textSecondary;
      text = 'Pending';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: AppTextStyles.small.copyWith(
          color: color,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  void _showPostDetail(Post post, int index) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PostDetailScreen(
          initialPost: post,
          onPostUpdated: (updatedPost) {
            setState(() {
              _posts[index] = updatedPost;
              _updateCounts();
            });
          },
        ),
      ),
    );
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
        return Icons.public;
    }
  }

  Widget _buildBottomActions() {
    final hasPending = _posts.any((p) => p.approvalStatus == 'pending');
    final pendingCount = _posts.where((p) => p.approvalStatus == 'pending').length;
    final allPosted = _posts.isNotEmpty && _posts.every((p) => p.status == 'posted');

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
        child: Row(
          children: [
            // Review Later button
            Expanded(
              child: OutlinedButton(
                onPressed: () => context.go('/home'),
                child: const Text('Review Later'),
              ),
            ),
            const SizedBox(width: 12),
            // Primary action button
            Expanded(
              flex: 2,
              child: allPosted
                  ? ElevatedButton(
                      onPressed: () => context.go('/home'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.success,
                      ),
                      child: const Text('All Done! →'),
                    )
                  : hasPending
                      ? ElevatedButton(
                          onPressed: _approveAll,
                          child: Text('Approve All ($pendingCount)'),
                        )
                      : ElevatedButton(
                          onPressed: () => context.go('/home'),
                          child: const Text('Done →'),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _approveAll() async {
    final pendingPosts = _posts.where((p) => p.approvalStatus == 'pending').toList();
    if (pendingPosts.isEmpty) return;

    try {
      final response = await _repository.approveAllPosts(
        pendingPosts.map((p) => p.id).toList(),
      );
      await _loadPosts();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Approved ${response.approved} posts'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed: ${e.toString()}'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }
}
