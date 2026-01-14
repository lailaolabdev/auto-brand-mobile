import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/storage/secure_storage.dart';
import '../../../../shared/models/post_model.dart';
import '../../data/models/content_plan_model.dart';
import '../widgets/brand_switcher.dart';
import '../widgets/empty_plans_state.dart';
import '../../../../shared/widgets/app_snackbar.dart';

class PlansDashboardScreen extends StatefulWidget {
  const PlansDashboardScreen({super.key});

  @override
  State<PlansDashboardScreen> createState() => _PlansDashboardScreenState();
}

class _PlansDashboardScreenState extends State<PlansDashboardScreen> {
  List<ContentPlanModel> _plans = [];
  Map<String, List<Post>> _planPosts = {}; // Cache posts for each plan
  String _currentBrandName = 'My Brand';
  String _currentBrandId = '';
  bool _isLoading = true;
  bool _hasError = false;

  // Stats
  int _pendingPosts = 0;
  int _approvedPosts = 0;
  int _scheduledPosts = 0;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    try {
      await _loadCurrentBrand();
      await _loadPlans();
      await _loadStats();
    } catch (e) {
      print('ERROR - Loading dashboard data: $e');
      setState(() => _hasError = true);
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _loadCurrentBrand() async {
    try {
      final dio = DioClient().dio;
      final response = await dio.get('/brands/current');
      final brandData = response.data['data'] ?? response.data;
      _currentBrandName = brandData['name'] ?? 'My Brand';
      _currentBrandId = brandData['id'] ?? '';
    } catch (e) {
      final storage = SecureStorage();
      final storedBrandId = await storage.getCurrentBrandId();
      if (storedBrandId != null && storedBrandId.isNotEmpty) {
        _currentBrandId = storedBrandId;
      }
    }
  }

  Future<void> _loadPlans() async {
    final brandId = _currentBrandId;
    if (brandId.isEmpty) {
      setState(() => _plans = []);
      return;
    }

    try {
      final dio = DioClient().dio;
      final response = await dio.get('/brands/$brandId/content-plans');

      List<dynamic> plansData = [];
      if (response.data is Map) {
        plansData = response.data['data'] ?? response.data['plans'] ?? [];
      } else if (response.data is List) {
        plansData = response.data;
      }

      final plans = <ContentPlanModel>[];
      for (var planJson in plansData) {
        try {
          final plan = ContentPlanModel.fromJson(planJson);
          plans.add(plan);
        } catch (e) {
          print('ERROR - Parsing plan: $e');
        }
      }

      setState(() {
        _plans = plans..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      });

      // Load posts for active plans to show previews
      for (var plan in plans.where((p) => !p.isCompleted).take(3)) {
        _loadPlanPosts(plan.id);
      }
    } catch (e) {
      print('ERROR - Loading plans: $e');
      setState(() => _plans = []);
    }
  }

  Future<void> _loadPlanPosts(String planId) async {
    try {
      final dio = DioClient().dio;
      final response = await dio.get('/content-plans/$planId/posts');
      if (response.data != null && response.data['data'] != null) {
        final postsData = response.data['data'] as List;
        setState(() {
          _planPosts[planId] = postsData.map((json) => Post.fromJson(json)).toList();
        });
      }
    } catch (e) {
      print('ERROR - Loading posts for plan $planId: $e');
    }
  }

  Future<void> _loadStats() async {
    // Calculate stats from loaded plans' posts
    int pending = 0;
    int approved = 0;
    int scheduled = 0;

    for (var plan in _plans) {
      final posts = _planPosts[plan.id] ?? [];
      for (var post in posts) {
        if (post.status == 'draft') pending++;
        if (post.status == 'approved') approved++;
        if (post.status == 'approved' || post.status == 'scheduled') scheduled++;
      }
    }

    setState(() {
      _pendingPosts = pending;
      _approvedPosts = approved;
      _scheduledPosts = scheduled;
    });
  }

  Future<void> _onRefresh() async {
    await _loadData();
  }

  void _onBrandChanged() {
    _loadData();
  }

  void _createNewPlan() {
    context.push('/content-planning/intro');
  }

  void _openPlanDetail(ContentPlanModel plan) {
    context.push('/plans/${plan.id}', extra: plan);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: BrandSwitcher(
          currentBrandId: _currentBrandId,
          currentBrandName: _currentBrandName,
          onBrandChanged: _onBrandChanged,
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () => AppSnackBar.showInfo(context, 'Notifications coming soon'),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _hasError
              ? _buildErrorState()
              : _plans.isEmpty
                  ? _buildEmptyStateWithRefresh()
                  : _buildModernDashboard(),
    );
  }

  Widget _buildEmptyStateWithRefresh() {
    return RefreshIndicator(
      onRefresh: _onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(
            height: MediaQuery.of(context).size.height * 0.7,
            child: EmptyPlansState(onCreatePlan: _createNewPlan),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 64, color: AppColors.error),
            const SizedBox(height: 16),
            Text('Failed to Load Plans', style: AppTextStyles.h2, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              'Please check your connection and try again',
              style: AppTextStyles.body.copyWith(color: AppColors.textSecondary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton(onPressed: _onRefresh, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }

  Widget _buildModernDashboard() {
    final activePlans = _plans.where((p) => !p.isCompleted).toList();
    final completedPlans = _plans.where((p) => p.isCompleted).toList();

    return RefreshIndicator(
      onRefresh: _onRefresh,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Create Button
            _buildCreateButton(),

            // Quick Stats Banner
            _buildQuickStats(),

            // Active Campaign Section
            if (activePlans.isNotEmpty) ...[
              _buildSectionHeader('🔥 Active Campaigns', activePlans.length, AppColors.primary),
              ...activePlans.map((plan) => _buildActivePlanCard(plan)),
            ],

            // Past Campaigns Gallery
            if (completedPlans.isNotEmpty) ...[
              _buildSectionHeader('📁 Past Campaigns', completedPlans.length, AppColors.success),
              _buildCompletedPlansGallery(completedPlans),
            ],

            const SizedBox(height: 100),
          ],
        ),
      ),
    );
  }

  Widget _buildCreateButton() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF6366F1).withValues(alpha: 0.3),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: _createNewPlan,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 24),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.auto_awesome, color: Colors.white, size: 22),
                  const SizedBox(width: 12),
                  Text(
                    'Create New Content Plan',
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQuickStats() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          _buildStatCard('📝', _pendingPosts.toString(), 'Pending', const Color(0xFFF59E0B)),
          const SizedBox(width: 12),
          _buildStatCard('✅', _approvedPosts.toString(), 'Approved', AppColors.success),
          const SizedBox(width: 12),
          _buildStatCard('📅', _scheduledPosts.toString(), 'Scheduled', AppColors.primary),
        ],
      ),
    );
  }

  Widget _buildStatCard(String emoji, String value, String label, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 24)),
            const SizedBox(height: 4),
            Text(
              value,
              style: AppTextStyles.h2.copyWith(
                color: color,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              label,
              style: AppTextStyles.small.copyWith(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, int count, Color color) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
      child: Row(
        children: [
          Text(title, style: AppTextStyles.h3),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '$count',
              style: AppTextStyles.small.copyWith(
                color: color,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActivePlanCard(ContentPlanModel plan) {
    final posts = _planPosts[plan.id] ?? [];
    final approvedCount = posts.where((p) => p.status == 'approved').length;
    final progress = posts.isNotEmpty ? approvedCount / posts.length : 0.0;

    // Get preview images from posts
    final previewImages = posts
        .where((p) => p.imageUrl != null && p.imageUrl!.isNotEmpty)
        .take(4)
        .map((p) => p.imageUrl!)
        .toList();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _openPlanDetail(plan),
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header row
                  Row(
                    children: [
                      // Preview images grid
                      if (previewImages.isNotEmpty)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: SizedBox(
                            width: 80,
                            height: 80,
                            child: _buildImageGrid(previewImages),
                          ),
                        )
                      else
                        Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.auto_awesome,
                            color: AppColors.primary,
                            size: 32,
                          ),
                        ),
                      const SizedBox(width: 16),
                      // Plan info
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              plan.name,
                              style: AppTextStyles.bodyMedium.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${plan.postsCount} posts • ${plan.durationLabel}',
                              style: AppTextStyles.small.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              plan.dateRange,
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
                          color: _getStatusColor(plan.status).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          plan.statusLabel,
                          style: AppTextStyles.small.copyWith(
                            color: _getStatusColor(plan.status),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // Progress bar
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '$approvedCount/${posts.length} posts ready',
                            style: AppTextStyles.small.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                          Text(
                            '${(progress * 100).toInt()}%',
                            style: AppTextStyles.small.copyWith(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: progress,
                          backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                          valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
                          minHeight: 6,
                        ),
                      ),
                    ],
                  ),
                  // Goals tags
                  if (plan.goals.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: plan.goalTitlesWithEmoji.take(3).map((goal) {
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF3F4F6),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            goal,
                            style: AppTextStyles.small.copyWith(fontSize: 12),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                  // Action buttons
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _openPlanDetail(plan),
                          icon: const Icon(Icons.visibility_outlined, size: 18),
                          label: const Text('Review Posts'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => context.go('/calendar'),
                          icon: const Icon(Icons.calendar_today, size: 18),
                          label: const Text('Calendar'),
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildImageGrid(List<String> images) {
    if (images.isEmpty) return const SizedBox();

    if (images.length == 1) {
      return CachedNetworkImage(
        imageUrl: images[0],
        fit: BoxFit.cover,
        width: 80,
        height: 80,
        placeholder: (context, url) => Container(color: Colors.grey.shade200),
        errorWidget: (context, url, error) => Container(
          color: Colors.grey.shade200,
          child: const Icon(Icons.image, color: Colors.grey),
        ),
      );
    }

    return GridView.count(
      crossAxisCount: 2,
      mainAxisSpacing: 2,
      crossAxisSpacing: 2,
      physics: const NeverScrollableScrollPhysics(),
      children: images.take(4).map((url) {
        return CachedNetworkImage(
          imageUrl: url,
          fit: BoxFit.cover,
          placeholder: (context, url) => Container(color: Colors.grey.shade200),
          errorWidget: (context, url, error) => Container(
            color: Colors.grey.shade200,
            child: const Icon(Icons.image, size: 16, color: Colors.grey),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildCompletedPlansGallery(List<ContentPlanModel> plans) {
    return SizedBox(
      height: 180,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: plans.length,
        itemBuilder: (context, index) {
          final plan = plans[index];
          return _buildCompletedPlanCard(plan);
        },
      ),
    );
  }

  Widget _buildCompletedPlanCard(ContentPlanModel plan) {
    return GestureDetector(
      onTap: () => _openPlanDetail(plan),
      child: Container(
        width: 140,
        margin: const EdgeInsets.only(right: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Cover image or gradient
            Container(
              height: 90,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AppColors.success.withValues(alpha: 0.8),
                    AppColors.success,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
              ),
              child: Stack(
                children: [
                  Center(
                    child: Icon(
                      Icons.check_circle,
                      color: Colors.white.withValues(alpha: 0.3),
                      size: 48,
                    ),
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '✓',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Info
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      plan.dateRange.split(' - ').first,
                      style: AppTextStyles.small.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${plan.postsCount} posts',
                      style: AppTextStyles.small.copyWith(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      plan.durationLabel,
                      style: AppTextStyles.small.copyWith(
                        color: AppColors.success,
                        fontWeight: FontWeight.w500,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'active':
        return AppColors.primary;
      case 'completed':
        return AppColors.success;
      case 'draft':
        return const Color(0xFFF59E0B);
      case 'failed':
        return AppColors.error;
      case 'queued':
      case 'processing':
        return AppColors.primary;
      default:
        return AppColors.textSecondary;
    }
  }
}
