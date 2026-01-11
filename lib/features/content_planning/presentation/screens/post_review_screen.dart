import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../shared/models/post_model.dart';
import '../../data/repositories/post_review_repository.dart';
import '../widgets/post_review_card.dart';
import '../widgets/regeneration_feedback_sheet.dart';

class PostReviewScreen extends StatefulWidget {
  final String planId;
  final int postsGenerated;
  final String packageName;

  const PostReviewScreen({
    super.key,
    required this.planId,
    required this.postsGenerated,
    required this.packageName,
  });

  @override
  State<PostReviewScreen> createState() => _PostReviewScreenState();
}

class _PostReviewScreenState extends State<PostReviewScreen> {
  final _repository = PostReviewRepository();
  List<Post> _posts = [];
  PostsReviewStats? _stats;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadPosts();
  }

  Future<void> _loadPosts() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final response = await _repository.getPostsForPlan(widget.planId);
      setState(() {
        _posts = response.posts;
        _stats = response.stats;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _handleApprove(Post post, int index) async {
    try {
      final response = await _repository.approvePost(post.id);
      
      setState(() {
        _posts[index] = response.post;
        _stats = PostsReviewStats(
          total: _stats!.total,
          approved: _stats!.approved + 1,
          pending: _stats!.pending - 1,
          regenerating: _stats!.regenerating,
          allApproved: response.allApproved,
        );
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(response.message),
            backgroundColor: AppColors.success,
          ),
        );
      }

      // Check if all posts are approved
      if (response.allApproved) {
        _showAllApprovedDialog();
      }
    } catch (e) {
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

  Future<void> _handleRegenerate(Post post, int index) async {
    await showRegenerationFeedbackSheet(
      context,
      post: post,
      onSubmit: (feedback, regenerateText, regenerateImage) async {
        Navigator.pop(context); // Close bottom sheet

        // Mark as regenerating locally
        setState(() {
          _posts[index] = post.copyWith(approvalStatus: 'regenerating');
        });

        try {
          final response = await _repository.regeneratePost(
            post.id,
            feedback: feedback,
            regenerateText: regenerateText,
            regenerateImage: regenerateImage,
          );

          setState(() {
            _posts[index] = response.post;
          });

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(response.message),
                backgroundColor: AppColors.success,
              ),
            );
          }
        } catch (e) {
          // Revert to pending on error
          setState(() {
            _posts[index] = post.copyWith(approvalStatus: 'pending');
          });

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Failed to regenerate: ${e.toString()}'),
                backgroundColor: AppColors.error,
              ),
            );
          }
        }
      },
    );
  }

  Future<void> _handlePublishNow(Post post, int index) async {
    // Show confirmation dialog
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Post Now?'),
        content: Text(
          'This will publish to ${post.platformTarget} immediately, bypassing the scheduled time.',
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

    // Show posting state
    setState(() {
      _posts[index] = post.copyWith(status: 'posting');
    });

    try {
      final response = await _repository.publishNow(post.id);

      setState(() {
        _posts[index] = response.post;
      });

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
      // Revert on error
      setState(() {
        _posts[index] = post;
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

  void _showAllApprovedDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.celebration, color: AppColors.success),
            const SizedBox(width: 8),
            const Text('All Posts Approved!'),
          ],
        ),
        content: const Text(
          'Great job! All your posts have been approved and are ready for automatic publishing on schedule.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Keep Reviewing'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              context.go('/home');
            },
            child: const Text('Go to Dashboard'),
          ),
        ],
      ),
    );
  }

  Future<void> _handleApproveAll() async {
    final pendingPosts = _posts.where((p) => p.isPending).toList();
    if (pendingPosts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No pending posts to approve')),
      );
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Approve All Posts?'),
        content: Text(
          'This will approve ${pendingPosts.length} pending posts. Are you sure?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Approve All'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final response = await _repository.approveAllPosts(
        pendingPosts.map((p) => p.id).toList(),
      );

      await _loadPosts(); // Reload to get fresh data

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Approved ${response.approved} posts'),
            backgroundColor: AppColors.success,
          ),
        );

        if (_stats?.allApproved == true) {
          _showAllApprovedDialog();
        }
      }
    } catch (e) {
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        automaticallyImplyLeading: false,
        title: const Text('Review Your Posts'),
        actions: [
          IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => context.go('/home'),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _buildErrorView()
              : _buildContent(),
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.error_outline, size: 48, color: AppColors.error),
          const SizedBox(height: 16),
          Text(
            'Failed to load posts',
            style: AppTextStyles.bodyMedium,
          ),
          const SizedBox(height: 8),
          Text(
            _error!,
            style: AppTextStyles.small.copyWith(color: AppColors.textSecondary),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: _loadPosts,
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    return Column(
      children: [
        // Stats header
        Container(
          padding: const EdgeInsets.all(16),
          color: AppColors.surface,
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildStatItem(
                    '${_stats?.approved ?? 0}',
                    'Approved',
                    AppColors.success,
                  ),
                  _buildStatItem(
                    '${_stats?.pending ?? 0}',
                    'Pending',
                    AppColors.warning,
                  ),
                  _buildStatItem(
                    '${_stats?.total ?? 0}',
                    'Total',
                    AppColors.primary,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Progress bar
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: _stats != null && _stats!.total > 0
                      ? _stats!.approved / _stats!.total
                      : 0,
                  backgroundColor: AppColors.divider,
                  valueColor: AlwaysStoppedAnimation(AppColors.success),
                  minHeight: 8,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _stats?.allApproved == true
                    ? '✅ All posts approved!'
                    : 'Review and approve each post',
                style: AppTextStyles.small.copyWith(
                  color: _stats?.allApproved == true
                      ? AppColors.success
                      : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),

        // Posts list
        Expanded(
          child: RefreshIndicator(
            onRefresh: _loadPosts,
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _posts.length,
              itemBuilder: (context, index) {
                final post = _posts[index];
                return PostReviewCard(
                  post: post,
                  index: index,
                  onApprove: () => _handleApprove(post, index),
                  onRegenerate: () => _handleRegenerate(post, index),
                  onPublishNow: () => _handlePublishNow(post, index),
                );
              },
            ),
          ),
        ),

        // Bottom action bar
        Container(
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
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => context.go('/home'),
                    child: const Text('Review Later'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: _stats?.pending == 0 ? null : _handleApproveAll,
                    child: Text(
                      _stats?.allApproved == true
                          ? 'All Approved ✓'
                          : 'Approve All (${_stats?.pending ?? 0})',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatItem(String value, String label, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: AppTextStyles.h2.copyWith(
            color: color,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: AppTextStyles.small.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

