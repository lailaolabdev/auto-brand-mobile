import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../chat/data/providers/chat_realtime_provider.dart';
import '../../data/models/conversation_model.dart';

class ConversationsScreen extends ConsumerStatefulWidget {
  const ConversationsScreen({super.key});

  @override
  ConsumerState<ConversationsScreen> createState() =>
      _ConversationsScreenState();
}

class _ConversationsScreenState extends ConsumerState<ConversationsScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late TabController _tabController;
  String _selectedFilter = 'all';

  final List<Map<String, String>> _filterTabs = [
    {'key': 'all', 'label': 'All'},
    {'key': 'active', 'label': 'Active'},
    {'key': 'interested', 'label': 'Interested'},
    {'key': 'completed', 'label': 'Completed'},
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _filterTabs.length, vsync: this);
    _tabController.addListener(_onTabChanged);
    
    // Add lifecycle observer to detect when screen becomes visible
    WidgetsBinding.instance.addObserver(this);

    // Initialize WebSocket connection and load data
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // CRITICAL: Clear currentConversationId when returning to list
      print('ConversationsScreen: 🔵 Screen initialized - clearing currentConversationId');
      _clearCurrentConversation();
      
      _initRealtime();
    });
  }

  Future<void> _initRealtime() async {
    if (!mounted) return;
    final notifier = ref.read(chatRealtimeProvider.notifier);
    // connect() is already called by MainScaffold, but calling it again is safe
    // (has internal guard to prevent duplicate connections)
    await notifier.connect();
    if (mounted) {
      await notifier.loadConversations(status: _selectedFilter);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tabController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed && mounted) {
      // Screen became visible - clear currentConversationId
      print('ConversationsScreen: 🔵 Screen resumed - clearing currentConversationId');
      _clearCurrentConversation();
    }
  }

  /// Safely clear currentConversationId
  void _clearCurrentConversation() {
    try {
      if (mounted) {
        ref.read(chatRealtimeProvider.notifier).setCurrentConversation(null);
      }
    } catch (e) {
      print('ConversationsScreen: ⚠️ Could not clear currentConversationId: $e');
    }
  }

  void _onTabChanged() {
    if (_tabController.indexIsChanging || !mounted) return;
    setState(() {
      _selectedFilter = _filterTabs[_tabController.index]['key']!;
    });
    if (mounted) {
      ref.read(chatRealtimeProvider.notifier).loadConversations(
            status: _selectedFilter,
          );
    }
  }

  Future<void> _refreshConversations() async {
    if (!mounted) return;
    await ref.read(chatRealtimeProvider.notifier).loadConversations(
          status: _selectedFilter,
        );
    if (mounted) {
      await ref.read(chatRealtimeProvider.notifier).loadUnreadSummary();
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
    // Use FOCUSED providers - only watch what this screen needs
    final conversations = ref.watch(conversationsListProvider);
    final isConnected = ref.watch(isChatConnectedProvider);
    final isLoading = ref.watch(isChatLoadingProvider);
    final totalUnread = ref.watch(totalUnreadProvider);
    final typingIndicators = ref.watch(typingIndicatorsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: Row(
          children: [
            const Text('AI Conversations'),
            const SizedBox(width: 8),
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color:
                    isConnected ? AppColors.success : AppColors.textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          if (totalUnread > 0)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Chip(
                label: Text(
                  '$totalUnread unread',
                  style: AppTextStyles.caption.copyWith(color: Colors.white),
                ),
                backgroundColor: AppColors.error,
                visualDensity: VisualDensity.compact,
              ),
            ),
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
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _refreshConversations,
              child: conversations.isEmpty
                  ? _buildEmptyState()
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      itemCount: conversations.length,
                      itemBuilder: (context, index) => _buildConversationTile(
                        conversations[index],
                        typingIndicators,
                      ),
                    ),
            ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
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
                child:
                    Icon(Icons.smart_toy, size: 64, color: AppColors.primary),
              ),
              const SizedBox(height: 24),
              Text('AI Conversations', style: AppTextStyles.h2),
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
      ),
    );
  }

  Widget _buildConversationTile(
    ConversationModel convo,
    Map<String, bool> typingIndicators,
  ) {
    final isTyping = typingIndicators[convo.id] ?? false;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: InkWell(
        onTap: () async {
          // Mark as read when opening conversation
          await ref
              .read(chatRealtimeProvider.notifier)
              .markConversationAsRead(convo.id);
          if (mounted) {
            context.push('/chat/${convo.id}');
          }
        },
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Avatar with unread indicator
              Stack(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: AppColors.primary.withOpacity(0.1),
                    backgroundImage: convo.customerProfilePhoto != null &&
                            convo.customerProfilePhoto!.isNotEmpty
                        ? NetworkImage(convo.customerProfilePhoto!)
                        : null,
                    child: convo.customerProfilePhoto == null ||
                            convo.customerProfilePhoto!.isEmpty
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
                  if (convo.unreadCount > 0)
                    Positioned(
                      top: -2,
                      right: -2,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: AppColors.error,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 20,
                          minHeight: 20,
                        ),
                        child: Text(
                          convo.unreadCount > 9 ? '9+' : '${convo.unreadCount}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  if (convo.isActive && convo.unreadCount == 0)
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
                              fontWeight: convo.unreadCount > 0
                                  ? FontWeight.bold
                                  : FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          _formatTime(convo.lastMessageAt),
                          style: AppTextStyles.caption.copyWith(
                            color: convo.unreadCount > 0
                                ? AppColors.primary
                                : AppColors.textSecondary,
                            fontWeight: convo.unreadCount > 0
                                ? FontWeight.w600
                                : FontWeight.normal,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),

                    // Typing indicator or last message
                    if (isTyping)
                      Row(
                        children: [
                          SizedBox(
                            width: 20,
                            height: 12,
                            child: _TypingDots(),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'typing...',
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.primary,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ],
                      )
                    else
                      Text(
                        convo.lastMessage ?? 'No messages yet',
                        style: AppTextStyles.body.copyWith(
                          color: convo.unreadCount > 0
                              ? AppColors.textPrimary
                              : AppColors.textSecondary,
                          fontWeight: convo.unreadCount > 0
                              ? FontWeight.w500
                              : FontWeight.normal,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),

                    const SizedBox(height: 8),

                    // Platform, state, and badges - Use Wrap to prevent overflow
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        // Platform badge
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.divider,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(convo.platformIcon,
                                  style: const TextStyle(fontSize: 10)),
                              const SizedBox(width: 3),
                              Text(
                                convo.platform,
                                style: AppTextStyles.caption
                                    .copyWith(fontSize: 10),
                              ),
                            ],
                          ),
                        ),

                        // State badge
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: _getStateColor(convo.state).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            convo.stateLabel,
                            style: AppTextStyles.caption.copyWith(
                              fontSize: 10,
                              color: _getStateColor(convo.state),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),

                        // AI enabled indicator
                        if (convo.aiEnabled)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 5, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.smart_toy,
                                    size: 10, color: AppColors.primary),
                                const SizedBox(width: 2),
                                Text(
                                  'AI',
                                  style: AppTextStyles.caption.copyWith(
                                    fontSize: 10,
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),

                        // Order badge
                        if (convo.hasOrder)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 5, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.success.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.shopping_bag,
                                    size: 10, color: AppColors.success),
                                const SizedBox(width: 2),
                                Text(
                                  'Order',
                                  style: AppTextStyles.caption.copyWith(
                                    fontSize: 10,
                                    color: AppColors.success,
                                  ),
                                ),
                              ],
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
}

/// Animated typing dots indicator
class _TypingDots extends StatefulWidget {
  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots>
    with TickerProviderStateMixin {
  late List<AnimationController> _controllers;
  late List<Animation<double>> _animations;

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(
      3,
      (i) => AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 400),
      ),
    );

    _animations = _controllers.map((controller) {
      return Tween<double>(begin: 0, end: -4).animate(
        CurvedAnimation(parent: controller, curve: Curves.easeInOut),
      );
    }).toList();

    _startAnimation();
  }

  void _startAnimation() async {
    while (mounted) {
      for (int i = 0; i < 3; i++) {
        if (!mounted) break;
        _controllers[i].forward();
        await Future.delayed(const Duration(milliseconds: 150));
      }
      for (int i = 0; i < 3; i++) {
        if (!mounted) break;
        _controllers[i].reverse();
        await Future.delayed(const Duration(milliseconds: 150));
      }
    }
  }

  @override
  void dispose() {
    for (var controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(3, (i) {
        return AnimatedBuilder(
          animation: _animations[i],
          builder: (context, child) {
            return Transform.translate(
              offset: Offset(0, _animations[i].value),
              child: Container(
                width: 4,
                height: 4,
                margin: const EdgeInsets.symmetric(horizontal: 1),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
              ),
            );
          },
        );
      }),
    );
  }
}
