import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:dio/dio.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/network/dio_client.dart';
import '../../data/models/conversation_model.dart';

class ConversationsScreen extends StatefulWidget {
  const ConversationsScreen({super.key});

  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends State<ConversationsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<ConversationModel> _conversations = [];
  bool _isLoading = true;
  String _selectedFilter = 'all';

  // Updated tabs to match API state values
  final List<Map<String, String>> _filterTabs = [
    {'key': 'all', 'label': 'All'},
    {'key': 'active', 'label': 'Active'}, // active=true query param
    {'key': 'interested', 'label': 'Interested'},
    {'key': 'completed', 'label': 'Completed'},
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _filterTabs.length, vsync: this);
    _tabController.addListener(_onTabChanged);
    _loadConversations();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _onTabChanged() {
    if (_tabController.indexIsChanging) return;
    setState(() {
      _selectedFilter = _filterTabs[_tabController.index]['key']!;
    });
    _loadConversations();
  }

  Future<void> _loadConversations() async {
    setState(() => _isLoading = true);
    try {
      final dio = DioClient().dio;
      String endpoint = '/brands/current/conversations';

      // Build query params based on filter
      final queryParams = <String, String>{};
      switch (_selectedFilter) {
        case 'active':
          queryParams['active'] = 'true';
          break;
        case 'interested':
          queryParams['state'] = 'interested';
          break;
        case 'completed':
          queryParams['state'] = 'completed';
          break;
        // 'all' - no filter
      }

      if (queryParams.isNotEmpty) {
        endpoint +=
            '?${queryParams.entries.map((e) => '${e.key}=${e.value}').join('&')}';
      }

      final response = await dio.get(endpoint);

      if (response.data != null && response.data['data'] != null) {
        final data = response.data['data'] as List;
        setState(() {
          _conversations =
              data.map((json) => ConversationModel.fromJson(json)).toList();
        });
      } else {
        setState(() => _conversations = []);
      }
    } on DioException catch (e) {
      print('ERROR - Loading conversations: $e');
      // Don't show error for 404 - API might not be ready yet
      // The empty state will show "No conversations" instead
      setState(() => _conversations = []);
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  String _formatTime(DateTime? time) {
    if (time == null) return '';
    final now = DateTime.now();
    final diff = now.difference(time);

    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return DateFormat('MMM d').format(time);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: const Text('AI Conversations'),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () {
              // TODO: Search conversations
            },
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: _filterTabs.map((tab) => Tab(text: tab['label'])).toList(),
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.textSecondary,
          indicatorColor: AppColors.primary,
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadConversations,
              child: _conversations.isEmpty
                  ? _buildEmptyState()
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      itemCount: _conversations.length,
                      itemBuilder: (context, index) =>
                          _buildConversationTile(_conversations[index]),
                    ),
            ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.smart_toy, size: 64, color: AppColors.primary),
            ),
            const SizedBox(height: 24),
            Text(
              'AI Conversations',
              style: AppTextStyles.h2,
            ),
            const SizedBox(height: 12),
            Text(
              'When customers message you on Facebook or TikTok, '
              'our AI will automatically respond and help close sales!',
              style:
                  AppTextStyles.body.copyWith(color: AppColors.textSecondary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: () => context.push('/connect-accounts'),
              icon: const Icon(Icons.link),
              label: const Text('Connect Social Accounts'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildConversationTile(ConversationModel convo) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: InkWell(
        onTap: () => context.push('/chat/${convo.id}'),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Avatar
              Stack(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: AppColors.primary.withOpacity(0.1),
                    backgroundImage: convo.customerProfilePhoto != null
                        ? NetworkImage(convo.customerProfilePhoto!)
                        : null,
                    child: convo.customerProfilePhoto == null
                        ? Text(
                            convo.customerName.isNotEmpty
                                ? convo.customerName[0].toUpperCase()
                                : '?',
                            style: AppTextStyles.h3.copyWith(
                              color: AppColors.primary,
                            ),
                          )
                        : null,
                  ),
                  // Active indicator
                  if (convo.isActive)
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          color: AppColors.success,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 12),

              // Content
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            convo.customerName,
                            style: AppTextStyles.bodyMedium.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          _formatTime(convo.lastMessageAt),
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),

                    // State badge and intent
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: _getStateColor(convo.state).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            convo.stateLabel,
                            style: AppTextStyles.caption.copyWith(
                              color: _getStateColor(convo.state),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        if (convo.lastIntent != null) ...[
                          const SizedBox(width: 8),
                          Icon(
                            _getIntentIcon(convo.lastIntent!),
                            size: 14,
                            color: AppColors.textSecondary,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Platform and order info
                    Row(
                      children: [
                        // Platform badge
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.divider,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(convo.platformIcon,
                                  style: const TextStyle(fontSize: 12)),
                              const SizedBox(width: 4),
                              Text(
                                convo.platform,
                                style: AppTextStyles.caption,
                              ),
                            ],
                          ),
                        ),

                        // Language badge
                        if (convo.detectedLanguage != null) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.divider,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              convo.detectedLanguage!.toUpperCase(),
                              style: AppTextStyles.caption.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],

                        // Order badge
                        if (convo.hasOrder) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.success.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.shopping_bag,
                                    size: 12, color: AppColors.success),
                                const SizedBox(width: 4),
                                Text(
                                  'Has Order',
                                  style: AppTextStyles.caption.copyWith(
                                    color: AppColors.success,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        // Converted badge
                        if (convo.convertedToOrder && !convo.hasOrder) ...[
                          const SizedBox(width: 8),
                          Icon(Icons.check_circle,
                              size: 16, color: AppColors.success),
                        ],

                        const Spacer(),

                        // Message count
                        Text(
                          '${convo.messageCount} msgs',
                          style: AppTextStyles.caption.copyWith(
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
      ),
    );
  }

  Color _getStateColor(String state) {
    switch (state) {
      case 'new':
        return Colors.blue;
      case 'browsing':
      case 'inquiry':
        return Colors.orange;
      case 'interested':
        return Colors.purple;
      case 'collecting_info':
        return Colors.indigo;
      case 'order_created':
      case 'payment_sent':
        return Colors.teal;
      case 'paid':
      case 'delivering':
        return AppColors.success;
      case 'completed':
        return AppColors.success;
      case 'cancelled':
      case 'abandoned':
        return AppColors.error;
      default:
        return AppColors.textSecondary;
    }
  }

  IconData _getIntentIcon(String intent) {
    switch (intent) {
      case 'price_inquiry':
        return Icons.attach_money;
      case 'product_inquiry':
        return Icons.help_outline;
      case 'order':
        return Icons.shopping_cart;
      case 'greeting':
        return Icons.waving_hand;
      case 'complaint':
        return Icons.warning;
      case 'tracking':
        return Icons.local_shipping;
      default:
        return Icons.chat_bubble_outline;
    }
  }
}
