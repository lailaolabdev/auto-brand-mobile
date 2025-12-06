import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../shared/widgets/app_snackbar.dart';
import '../../../../shared/models/post_model.dart';
import '../../data/models/content_plan_model.dart';

class PlanDetailScreen extends StatefulWidget {
  final ContentPlanModel plan;

  const PlanDetailScreen({
    super.key,
    required this.plan,
  });

  @override
  State<PlanDetailScreen> createState() => _PlanDetailScreenState();
}

class _PlanDetailScreenState extends State<PlanDetailScreen> {
  List<Post> _posts = [];
  bool _isLoading = false;
  bool _showAllPosts = false;

  @override
  void initState() {
    super.initState();
    _loadPosts();
  }

  Future<void> _loadPosts() async {
    setState(() => _isLoading = true);
    try {
      final dio = DioClient().dio;
      final response = await dio.get('/content-plans/${widget.plan.id}/posts');

      if (response.data != null && response.data['data'] != null) {
        final postsData = response.data['data'] as List;
        setState(() {
          _posts = postsData.map((json) => Post.fromJson(json)).toList();
        });
        print('✅ Loaded ${_posts.length} posts for plan ${widget.plan.id}');
      }
    } on DioException catch (e) {
      print('ERROR - Loading posts: $e');
      if (mounted) {
        AppSnackBar.showError(
          context,
          e.response?.data['error'] ?? 'Failed to load posts',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: const Text('Plan Details'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Plan Name
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.plan.statusIcon,
                    style: const TextStyle(fontSize: 32)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    widget.plan.name,
                    style: AppTextStyles.h1,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Overview Card
            _buildCard(
              icon: Icons.info_outline,
              title: 'Overview',
              children: [
                _buildInfoRow(
                  '📅',
                  'Duration',
                  widget.plan.dateRange,
                ),
                _buildInfoRow(
                  '📝',
                  'Posts',
                  '${widget.plan.postsCount} posts',
                ),
                _buildInfoRow(
                  '⏱️',
                  'Status',
                  widget.plan.statusLabel,
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Goals Card
            if (widget.plan.goals.isNotEmpty)
              _buildCard(
                icon: Icons.flag_outlined,
                title: 'Goals',
                children: widget.plan.goalTitles
                    .map((goal) => _buildListItem(goal))
                    .toList(),
              ),
            if (widget.plan.goals.isNotEmpty) const SizedBox(height: 16),

            // Themes Card
            if (widget.plan.contentThemes.isNotEmpty)
              _buildCard(
                icon: Icons.palette_outlined,
                title: 'Content Themes',
                children: widget.plan.themeTitles
                    .map((theme) => _buildListItem(theme))
                    .toList(),
              ),
            if (widget.plan.contentThemes.isNotEmpty)
              const SizedBox(height: 16),

            // Target Audience
            if (widget.plan.targetAudience.isNotEmpty)
              _buildCard(
                icon: Icons.people_outline,
                title: 'Target Audience',
                children: [
                  Text(
                    widget.plan.targetAudience,
                    style: AppTextStyles.body,
                  ),
                ],
              ),
            if (widget.plan.targetAudience.isNotEmpty)
              const SizedBox(height: 16),

            // Posts Section
            _buildPostsSection(),
            const SizedBox(height: 32),

            // Actions
            ElevatedButton(
              onPressed: () => context.go('/calendar'),
              child: const Text('View Posts in Calendar'),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => context.go('/content-planning/intro'),
              child: const Text('Create Another Plan'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPostsSection() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.article_outlined,
                    color: AppColors.primary, size: 24),
                const SizedBox(width: 12),
                Text(
                  'Posts in This Plan',
                  style: AppTextStyles.h3,
                ),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${_posts.length} posts',
                    style: AppTextStyles.small.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (_isLoading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (_posts.isEmpty)
              Padding(
                padding: const EdgeInsets.all(32),
                child: Center(
                  child: Column(
                    children: [
                      Icon(
                        Icons.article_outlined,
                        size: 48,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'No posts yet',
                        style: AppTextStyles.body.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              Column(
                children: [
                  ...(_showAllPosts
                          ? _posts
                          : (_posts.length > 3
                              ? _posts.take(3).toList()
                              : _posts))
                      .map((post) => _buildPostCard(post)),
                  if (_posts.length > 3)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: TextButton.icon(
                        onPressed: () {
                          setState(() {
                            _showAllPosts = !_showAllPosts;
                          });
                        },
                        icon: Icon(
                          _showAllPosts ? Icons.expand_less : Icons.expand_more,
                        ),
                        label: Text(
                          _showAllPosts
                              ? 'Show Less'
                              : 'Show All ${_posts.length} Posts',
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

  Widget _buildPostCard(Post post) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () => context.push('/post/${post.id}'),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Image thumbnail
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: (post.imageUrl != null && post.imageUrl!.isNotEmpty)
                    ? CachedNetworkImage(
                        imageUrl: post.imageUrl!,
                        width: 60,
                        height: 60,
                        fit: BoxFit.cover,
                        placeholder: (context, url) => Container(
                          width: 60,
                          height: 60,
                          color: AppColors.divider,
                          child: const Icon(Icons.image,
                              color: AppColors.textSecondary, size: 20),
                        ),
                        errorWidget: (context, url, error) => Container(
                          width: 60,
                          height: 60,
                          color: AppColors.divider,
                          child: const Icon(Icons.broken_image,
                              color: AppColors.textSecondary, size: 20),
                        ),
                      )
                    : Container(
                        width: 60,
                        height: 60,
                        color: AppColors.divider,
                        child: const Icon(Icons.image,
                            color: AppColors.textSecondary, size: 20),
                      ),
              ),
              const SizedBox(width: 12),
              // Post details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Caption preview and status badge row
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            post.caption,
                            style: AppTextStyles.bodyMedium,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _buildStatusBadge(post.status),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // Scheduled time
                    Row(
                      children: [
                        Icon(
                          Icons.schedule,
                          size: 14,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            DateFormat('MMM d, yyyy • h:mm a')
                                .format(post.scheduledTime),
                            style: AppTextStyles.small.copyWith(
                              color: AppColors.textSecondary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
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
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    Color color;
    String label;

    switch (status.toLowerCase()) {
      case 'draft':
        color = AppColors.warning;
        label = 'DRAFT';
        break;
      case 'approved':
        color = AppColors.primary;
        label = 'APPROVED';
        break;
      case 'posted':
        color = AppColors.success;
        label = 'POSTED';
        break;
      case 'failed':
        color = AppColors.error;
        label = 'FAILED';
        break;
      case 'paused':
        color = AppColors.textSecondary;
        label = 'PAUSED';
        break;
      default:
        color = AppColors.textSecondary;
        label = status.toUpperCase();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: AppTextStyles.caption.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildCard({
    required IconData icon,
    required String title,
    required List<Widget> children,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: AppColors.primary, size: 24),
                const SizedBox(width: 12),
                Text(
                  title,
                  style: AppTextStyles.h3,
                ),
              ],
            ),
            const SizedBox(height: 16),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String emoji, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 20)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: AppTextStyles.body.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Text(
            value,
            style: AppTextStyles.bodyMedium.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildListItem(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(Icons.check_circle, size: 18, color: AppColors.success),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: AppTextStyles.body),
          ),
        ],
      ),
    );
  }
}
