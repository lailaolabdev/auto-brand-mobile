import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:dio/dio.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../shared/widgets/app_snackbar.dart';
import '../../../orders/data/models/order_model.dart';
import '../../../conversations/data/models/conversation_model.dart';
import '../../../plans/presentation/widgets/brand_switcher.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool _isLoading = true;
  OrderStats? _stats;
  List<OrderModel> _recentOrders = [];
  List<ConversationModel> _activeConversations = [];
  int _scheduledPostsToday = 0;
  String _currentBrandName = 'Loading...';

  @override
  void initState() {
    super.initState();
    _loadCurrentBrand();
    _loadDashboardData();
  }

  Future<void> _loadCurrentBrand() async {
    try {
      final dio = DioClient().dio;
      final response = await dio.get('/brands/current');
      if (response.data != null && mounted) {
        setState(() {
          _currentBrandName = response.data['name'] ?? 'My Brand';
        });
      }
    } catch (e) {
      print('ERROR - Loading current brand: $e');
      if (mounted) {
        setState(() {
          _currentBrandName = 'My Brand';
        });
      }
    }
  }

  Future<void> _loadDashboardData() async {
    setState(() => _isLoading = true);
    try {
      final dio = DioClient().dio;

      // Load order stats
      try {
        final statsResponse = await dio.get('/brands/current/orders/stats');
        if (statsResponse.data != null) {
          _stats = OrderStats.fromJson(statsResponse.data);
        }
      } catch (e) {
        print('Stats API not ready: $e');
        _stats = OrderStats(
          totalOrders: 0,
          pendingOrders: 0,
          completedOrders: 0,
          totalRevenue: 0,
          todayRevenue: 0,
          todayOrders: 0,
        );
      }

      // Load recent orders
      try {
        final ordersResponse = await dio.get('/brands/current/orders?limit=3');
        if (ordersResponse.data != null &&
            ordersResponse.data['data'] != null) {
          final ordersData = ordersResponse.data['data'] as List;
          _recentOrders =
              ordersData.map((json) => OrderModel.fromJson(json)).toList();
        }
      } catch (e) {
        print('Orders API not ready: $e');
      }

      // Load active conversations
      try {
        final convoResponse = await dio
            .get('/brands/current/conversations?status=active&limit=3');
        if (convoResponse.data != null && convoResponse.data['data'] != null) {
          final convoData = convoResponse.data['data'] as List;
          _activeConversations = convoData
              .map((json) => ConversationModel.fromJson(json))
              .toList();
        }
      } catch (e) {
        print('Conversations API not ready: $e');
      }

      // Load today's scheduled posts count
      try {
        final today = DateTime.now();
        final postsResponse = await dio.get(
            '/posts?brand_id=current&date=${DateFormat('yyyy-MM-dd').format(today)}');
        if (postsResponse.data != null && postsResponse.data['data'] != null) {
          _scheduledPostsToday = (postsResponse.data['data'] as List).length;
        }
      } catch (e) {
        print('Posts API error: $e');
      }

      if (mounted) {
        setState(() => _isLoading = false);
      }
    } on DioException catch (e) {
      print('ERROR - Loading dashboard: $e');
      if (mounted) {
        setState(() => _isLoading = false);
        AppSnackBar.showError(context, 'Failed to load dashboard data');
      }
    }
  }

  String _formatCurrency(double amount) {
    return '₭${amount.toStringAsFixed(0).replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]},',
        )}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: BrandSwitcher(
          currentBrandName: _currentBrandName,
          onBrandChanged: () {
            _loadCurrentBrand();
            _loadDashboardData();
          },
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () {
              // TODO: Notifications
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadDashboardData,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Revenue Card
                    _buildRevenueCard(),
                    const SizedBox(height: 16),

                    // Order Status Quick Stats
                    _buildOrderStatusCards(),
                    const SizedBox(height: 24),

                    // AI Chat Activity
                    _buildSectionHeader(
                      '💬 AI Chat Activity',
                      onTap: () => context.go('/chats'),
                    ),
                    const SizedBox(height: 12),
                    _buildChatActivityCard(),
                    const SizedBox(height: 24),

                    // Recent Orders
                    _buildSectionHeader(
                      '📦 Recent Orders',
                      onTap: () => context.go('/orders'),
                    ),
                    const SizedBox(height: 12),
                    _buildRecentOrdersList(),
                    const SizedBox(height: 24),

                    // Content Today
                    _buildSectionHeader(
                      '📅 Content Today',
                      onTap: () => context.go('/content'),
                    ),
                    const SizedBox(height: 12),
                    _buildContentCard(),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildRevenueCard() {
    return Card(
      color: AppColors.primary,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.account_balance_wallet,
                    color: Colors.white.withOpacity(0.8)),
                const SizedBox(width: 8),
                Text(
                  "Today's Revenue",
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: Colors.white.withOpacity(0.8),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              _formatCurrency(_stats?.todayRevenue ?? 0),
              style: AppTextStyles.h1.copyWith(
                color: Colors.white,
                fontSize: 32,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${_stats?.todayOrders ?? 0} orders today',
              style: AppTextStyles.body.copyWith(
                color: Colors.white.withOpacity(0.8),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOrderStatusCards() {
    return Row(
      children: [
        Expanded(
          child: _buildStatusCard(
            icon: Icons.fiber_new,
            label: 'New',
            count: _stats?.pendingOrders ?? 0,
            color: AppColors.warning,
            onTap: () => context.go('/orders?status=pending'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildStatusCard(
            icon: Icons.restaurant,
            label: 'Preparing',
            count: 0, // TODO: Add preparing count to stats
            color: AppColors.primary,
            onTap: () => context.go('/orders?status=preparing'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildStatusCard(
            icon: Icons.check_circle,
            label: 'Done',
            count: _stats?.completedOrders ?? 0,
            color: AppColors.success,
            onTap: () => context.go('/orders?status=delivered'),
          ),
        ),
      ],
    );
  }

  Widget _buildStatusCard({
    required IconData icon,
    required String label,
    required int count,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Icon(icon, color: color, size: 28),
              const SizedBox(height: 8),
              Text(
                count.toString(),
                style: AppTextStyles.h2.copyWith(color: color),
              ),
              Text(
                label,
                style: AppTextStyles.small.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, {VoidCallback? onTap}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title, style: AppTextStyles.h3),
        if (onTap != null)
          TextButton(
            onPressed: onTap,
            child: const Text('View All →'),
          ),
      ],
    );
  }

  Widget _buildChatActivityCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                _buildChatStat(
                  icon: Icons.chat_bubble,
                  value: '${_activeConversations.length}',
                  label: 'Active Chats',
                  color: AppColors.success,
                ),
                const SizedBox(width: 24),
                _buildChatStat(
                  icon: Icons.smart_toy,
                  value: '0', // TODO: Add AI reply count
                  label: 'AI Replies',
                  color: AppColors.primary,
                ),
                const SizedBox(width: 24),
                _buildChatStat(
                  icon: Icons.shopping_cart,
                  value: '0', // TODO: Add orders from chat count
                  label: 'Orders',
                  color: AppColors.secondary,
                ),
              ],
            ),
            if (_activeConversations.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 8),
              ..._activeConversations
                  .take(2)
                  .map((convo) => _buildConvoItem(convo)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildChatStat({
    required IconData icon,
    required String value,
    required String label,
    required Color color,
  }) {
    return Column(
      children: [
        Icon(icon, color: color, size: 24),
        const SizedBox(height: 4),
        Text(value, style: AppTextStyles.h3.copyWith(color: color)),
        Text(
          label,
          style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary),
        ),
      ],
    );
  }

  Widget _buildConvoItem(ConversationModel convo) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: InkWell(
        onTap: () => context.push('/chats/${convo.id}'),
        child: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: AppColors.primary.withOpacity(0.1),
              child: Text(
                convo.customerName.isNotEmpty
                    ? convo.customerName[0].toUpperCase()
                    : '?',
                style: TextStyle(color: AppColors.primary),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(convo.customerName, style: AppTextStyles.bodyMedium),
                  if (convo.lastMessage != null)
                    Text(
                      convo.lastMessage!,
                      style: AppTextStyles.small.copyWith(
                        color: AppColors.textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            Text(
              convo.platformIcon,
              style: const TextStyle(fontSize: 20),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentOrdersList() {
    if (_recentOrders.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Center(
            child: Column(
              children: [
                Icon(Icons.inbox_outlined,
                    size: 48, color: AppColors.textSecondary),
                const SizedBox(height: 12),
                Text(
                  'No orders yet',
                  style: AppTextStyles.body.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      children: _recentOrders
          .map((order) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  onTap: () => context.push('/orders/${order.id}'),
                  leading: Text(
                    order.statusIcon,
                    style: const TextStyle(fontSize: 28),
                  ),
                  title: Text(
                    order.customerName,
                    style: AppTextStyles.bodyMedium,
                  ),
                  subtitle: Text(
                    '${order.items.length} items • ${_formatCurrency(order.total)}',
                    style: AppTextStyles.small,
                  ),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: _getStatusColor(order.status).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          order.statusLabel,
                          style: AppTextStyles.caption.copyWith(
                            color: _getStatusColor(order.status),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        DateFormat.jm().format(order.createdAt),
                        style: AppTextStyles.caption,
                      ),
                    ],
                  ),
                ),
              ))
          .toList(),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'pending':
        return AppColors.warning;
      case 'confirmed':
      case 'preparing':
        return AppColors.primary;
      case 'delivered':
        return AppColors.success;
      case 'cancelled':
        return AppColors.error;
      default:
        return AppColors.textSecondary;
    }
  }

  Widget _buildContentCard() {
    return Card(
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.primary.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(Icons.calendar_today, color: AppColors.primary),
        ),
        title: Text(
          '$_scheduledPostsToday posts scheduled',
          style: AppTextStyles.bodyMedium,
        ),
        subtitle: Text(
          'for today',
          style: AppTextStyles.small.copyWith(color: AppColors.textSecondary),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.go('/content'),
      ),
    );
  }
}
