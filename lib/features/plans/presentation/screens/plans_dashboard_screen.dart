import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/storage/secure_storage.dart';
import '../../data/models/content_plan_model.dart';
import '../widgets/brand_switcher.dart';
import '../widgets/plan_card.dart';
import '../widgets/empty_plans_state.dart';
import '../../../../shared/widgets/app_snackbar.dart';

class PlansDashboardScreen extends StatefulWidget {
  const PlansDashboardScreen({super.key});

  @override
  State<PlansDashboardScreen> createState() => _PlansDashboardScreenState();
}

class _PlansDashboardScreenState extends State<PlansDashboardScreen> {
  List<ContentPlanModel> _plans = [];
  String _currentBrandName = 'My Brand';
  String _currentBrandId = '';
  bool _isLoading = true;
  bool _hasError = false;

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
      await Future.wait([
        _loadCurrentBrand(),
        _loadPlans(),
      ]);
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
      setState(() {
        _currentBrandName = brandData['name'] ?? 'My Brand';
        _currentBrandId = brandData['id'] ?? '';
      });
    } catch (e) {
      print('ERROR - Loading current brand: $e');
    }
  }

  Future<void> _loadPlans() async {
    try {
      // WORKAROUND: Backend doesn't have /brands/current/content-plans yet
      // So we get plans from storage (saved from wizard)
      final storage = SecureStorage();
      final currentBrandId = await storage.getCurrentBrandId();

      // Try to get plans from storage first (saved from wizard)
      final savedPlans = await storage.getAllPlans();

      print(
          'Plans Dashboard: Found ${savedPlans.length} total plans in storage');
      print('Current brand ID: $currentBrandId');

      if (savedPlans.isNotEmpty) {
        final plans = <ContentPlanModel>[];
        for (var planData in savedPlans) {
          try {
            print('\n--- Parsing plan: ${planData['id']} ---');
            print('Plan brand_id: ${planData['brand_id']}');
            print('Plan status: ${planData['status']}');
            print('Plan keys: ${planData.keys.join(", ")}');

            final plan = ContentPlanModel.fromJson(planData);

            // Only show plans for current brand
            if (plan.brandId == currentBrandId) {
              plans.add(plan);
              print('✅ Added plan to list: ${plan.name}');
            } else {
              print('⏭️  Skipped (different brand): ${plan.name}');
            }
          } catch (e, stackTrace) {
            print('❌ ERROR - Parsing saved plan: $e');
            print('Plan data: $planData');
            print('Stack trace: $stackTrace');
          }
        }

        print(
            '\n✅ Successfully loaded ${plans.length} of ${savedPlans.length} plans for current brand');
        setState(() {
          _plans = plans..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        });
      } else {
        // No saved plans, start empty
        print('⚠️ No plans found in storage');
        setState(() => _plans = []);
      }
    } catch (e, stackTrace) {
      print('❌ ERROR - Loading plans: $e');
      print('Stack trace: $stackTrace');
      setState(() => _plans = []);
    }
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

  void _showPlanMenu(ContentPlanModel plan) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.visibility),
              title: const Text('View Details'),
              onTap: () {
                Navigator.pop(context);
                _openPlanDetail(plan);
              },
            ),
            ListTile(
              leading: const Icon(Icons.calendar_today),
              title: const Text('View in Calendar'),
              onTap: () {
                Navigator.pop(context);
                context.go('/calendar');
              },
            ),
            ListTile(
              leading: const Icon(Icons.copy),
              title: const Text('Duplicate Plan'),
              onTap: () {
                Navigator.pop(context);
                AppSnackBar.showInfo(context, 'Duplicate feature coming soon');
              },
            ),
            ListTile(
              leading: Icon(Icons.delete, color: AppColors.error),
              title:
                  Text('Delete Plan', style: TextStyle(color: AppColors.error)),
              onTap: () {
                Navigator.pop(context);
                _confirmDeletePlan(plan);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDeletePlan(ContentPlanModel plan) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Plan?'),
        content: Text(
            'Are you sure you want to delete "${plan.name}"? This will also delete all ${plan.postsCount} posts.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      // TODO: Delete plan via API
      final storage = SecureStorage();
      await storage.deletePlan(plan.id);
      _loadPlans();
      if (mounted) {
        AppSnackBar.showSuccess(context, 'Plan deleted');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: BrandSwitcher(
          currentBrandId: _currentBrandId,
          currentBrandName: _currentBrandName,
          onBrandChanged: _onBrandChanged,
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () {
              AppSnackBar.showInfo(context, 'Notifications coming soon');
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _hasError
              ? _buildErrorState()
              : _plans.isEmpty
                  ? EmptyPlansState(onCreatePlan: _createNewPlan)
                  : _buildPlansList(),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline,
              size: 64,
              color: AppColors.error,
            ),
            const SizedBox(height: 16),
            Text(
              'Failed to Load Plans',
              style: AppTextStyles.h2,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Please check your connection and try again',
              style: AppTextStyles.body.copyWith(
                color: AppColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _onRefresh,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlansList() {
    final activePlans = _plans.where((p) => !p.isCompleted).toList();
    final completedPlans = _plans.where((p) => p.isCompleted).toList();

    return RefreshIndicator(
      onRefresh: _onRefresh,
      child: CustomScrollView(
        slivers: [
          // Hero Create Button
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ElevatedButton(
                onPressed: _createNewPlan,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.auto_awesome, size: 24),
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

          // Active Plans Section
          if (activePlans.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                child: Row(
                  children: [
                    Text(
                      'Active Plans',
                      style: AppTextStyles.h3,
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${activePlans.length}',
                        style: AppTextStyles.small.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final plan = activePlans[index];
                    return PlanCard(
                      plan: plan,
                      onTap: () => _openPlanDetail(plan),
                      onMenuTap: () => _showPlanMenu(plan),
                    );
                  },
                  childCount: activePlans.length,
                ),
              ),
            ),
          ],

          // Completed Plans Section
          if (completedPlans.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
                child: Row(
                  children: [
                    Text(
                      'Completed Plans',
                      style: AppTextStyles.h3,
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.success.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${completedPlans.length}',
                        style: AppTextStyles.small.copyWith(
                          color: AppColors.success,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final plan = completedPlans[index];
                    return PlanCard(
                      plan: plan,
                      onTap: () => _openPlanDetail(plan),
                      onMenuTap: () => _showPlanMenu(plan),
                    );
                  },
                  childCount: completedPlans.length,
                ),
              ),
            ),
          ],

          // Bottom padding
          const SliverToBoxAdapter(
            child: SizedBox(height: 24),
          ),
        ],
      ),
    );
  }
}
