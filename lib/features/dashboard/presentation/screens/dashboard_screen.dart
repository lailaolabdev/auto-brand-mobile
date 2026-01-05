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
  String _currentBrandName = 'Loading...';
  String _currentBrandId = '';

  // Analytics data
  Map<String, dynamic> _overview = {};
  List<OrderModel> _recentOrders = [];
  List<ConversationModel> _activeConversations = [];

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
        final brandData = response.data['data'] ?? response.data;
        setState(() {
          _currentBrandName = brandData['name'] ?? 'My Brand';
          _currentBrandId = brandData['id'] ?? '';
        });
      }
    } catch (e) {
      print('ERROR - Loading current brand: $e');
      if (mounted) {
        setState(() {
          _currentBrandName = 'My Brand';
          _currentBrandId = '';
        });
      }
    }
  }

  Future<void> _loadDashboardData() async {
    setState(() => _isLoading = true);
    try {
      final dio = DioClient().dio;

      // Load overview analytics using the new Analytics API
      try {
        final overviewResponse =
            await dio.get('/brands/current/analytics/overview');
        if (overviewResponse.data != null) {
          _overview = Map<String, dynamic>.from(overviewResponse.data);
        }
      } catch (e) {
        print('Analytics API not ready, using fallback: $e');
        // Fallback: try orders/stats endpoint
        try {
          final statsResponse = await dio.get('/brands/current/orders/stats');
          if (statsResponse.data != null) {
            _overview = Map<String, dynamic>.from(statsResponse.data);
          }
        } catch (e2) {
          print('Stats API not ready either: $e2');
          _overview = {
            'total_orders': 0,
            'pending_orders': 0,
            'completed_orders': 0,
            'total_revenue': 0,
            'today_revenue': 0,
            'today_orders': 0,
            'active_conversations': 0,
            'total_posts': 0,
          };
        }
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
        _recentOrders = [];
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
        _activeConversations = [];
      }

      if (mounted) {
        setState(() => _isLoading = false);
      }
    } on DioException catch (e) {
      print('ERROR - Loading dashboard: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  String _formatCurrency(dynamic amount) {
    double value = 0;
    if (amount is int) {
      value = amount.toDouble();
    } else if (amount is double) {
      value = amount;
    } else if (amount is String) {
      value = double.tryParse(amount) ?? 0;
    }

    final currency = _overview['currency'] ?? 'LAK';
    if (currency == 'LAK') {
      return '₭${value.toStringAsFixed(0).replaceAllMapped(
            RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
            (Match m) => '${m[1]},',
          )}';
    }
    return '\$${value.toStringAsFixed(2)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: BrandSwitcher(
          currentBrandId: _currentBrandId,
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
              AppSnackBar.showInfo(context, 'Notifications coming soon');
            },
          ),
        ],
      ),
      // Instant Post FAB
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          if (_currentBrandId.isEmpty) {
            AppSnackBar.showError(context, 'Please select a brand first');
            return;
          }
          context.push('/instant-post/input');
        },
        backgroundColor: AppColors.secondary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.flash_on),
        label: const Text('Instant Post'),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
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
                      '📅 Content',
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
    final todayRevenue = _overview['today_revenue'] ?? 0;
    final todayOrders = _overview['today_orders'] ?? 0;
    final monthRevenue =
        _overview['month_revenue'] ?? _overview['total_revenue'] ?? 0;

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
              _formatCurrency(todayRevenue),
              style: AppTextStyles.h1.copyWith(
                color: Colors.white,
                fontSize: 32,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '$todayOrders orders today',
                  style: AppTextStyles.body.copyWith(
                    color: Colors.white.withOpacity(0.8),
                  ),
                ),
                Text(
                  'This month: ${_formatCurrency(monthRevenue)}',
                  style: AppTextStyles.small.copyWith(
                    color: Colors.white.withOpacity(0.7),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOrderStatusCards() {
    final pendingOrders = _overview['pending_orders'] ?? 0;
    final completedOrders = _overview['completed_orders'] ?? 0;

    return Row(
      children: [
        Expanded(
          child: _buildStatusCard(
            icon: Icons.fiber_new,
            label: 'New',
            count: pendingOrders,
            color: AppColors.warning,
            onTap: () => context.go('/orders'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildStatusCard(
            icon: Icons.restaurant,
            label: 'Preparing',
            count: 0,
            color: AppColors.primary,
            onTap: () => context.go('/orders'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildStatusCard(
            icon: Icons.check_circle,
            label: 'Done',
            count: completedOrders,
            color: AppColors.success,
            onTap: () => context.go('/orders'),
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
    final activeChats =
        _overview['active_conversations'] ?? _activeConversations.length;
    final totalMessages = _overview['total_messages'] ?? 0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                _buildChatStat(
                  icon: Icons.chat_bubble,
                  value: '$activeChats',
                  label: 'Active Chats',
                  color: AppColors.success,
                ),
                const SizedBox(width: 24),
                _buildChatStat(
                  icon: Icons.smart_toy,
                  value: '$totalMessages',
                  label: 'Messages',
                  color: AppColors.primary,
                ),
                const SizedBox(width: 24),
                _buildChatStat(
                  icon: Icons.shopping_cart,
                  value: '${_overview['today_orders'] ?? 0}',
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
        onTap: () => context.push('/chat/${convo.id}'),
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
                const SizedBox(height: 8),
                Text(
                  'Orders will appear here when customers place them',
                  style: AppTextStyles.small.copyWith(
                    color: AppColors.textSecondary,
                  ),
                  textAlign: TextAlign.center,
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
                  onTap: () => context.push('/order/${order.id}'),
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
    final totalPosts = _overview['total_posts'] ?? 0;
    final draftPosts = _overview['draft_posts'] ?? 0;
    final postedPosts = _overview['posted_posts'] ?? 0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.auto_awesome, color: AppColors.primary),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$totalPosts total posts',
                        style: AppTextStyles.bodyMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$draftPosts drafts • $postedPosts published',
                        style: AppTextStyles.small.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => context.go('/content'),
                    icon: const Icon(Icons.dashboard, size: 18),
                    label: const Text('Plans'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => context.push('/content-planning/intro'),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Create'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
