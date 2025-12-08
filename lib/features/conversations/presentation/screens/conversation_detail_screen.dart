import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:dio/dio.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../shared/widgets/app_snackbar.dart';
import '../../../chat/data/providers/chat_realtime_provider.dart';
import '../../../chat/data/services/chat_websocket_service.dart';
import '../../data/models/conversation_model.dart';

class ConversationDetailScreen extends ConsumerStatefulWidget {
  final String conversationId;

  const ConversationDetailScreen({super.key, required this.conversationId});

  @override
  ConsumerState<ConversationDetailScreen> createState() =>
      _ConversationDetailScreenState();
}

class _ConversationDetailScreenState
    extends ConsumerState<ConversationDetailScreen> {
  bool _isLoading = true;
  bool _isDisposed = false;
  ConversationModel? _conversation;
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _isSending = false;
  Timer? _typingDebounce;

  // Track the first unread message index
  int? _firstUnreadIndex;
  int _previousMessageCount = 0;

  @override
  void initState() {
    super.initState();
    _loadConversation();

    // Tell provider we're viewing this conversation
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_isDisposed) {
        ref
            .read(chatRealtimeProvider.notifier)
            .setCurrentConversation(widget.conversationId);
      }
    });
  }

  @override
  void dispose() {
    _isDisposed = true;
    _messageController.dispose();
    _scrollController.dispose();
    _typingDebounce?.cancel();

    // Tell provider we're no longer viewing this conversation
    ref.read(chatRealtimeProvider.notifier).setCurrentConversation(null);

    // Unsubscribe from this conversation
    ref.read(chatWebSocketServiceProvider).unsubscribe([widget.conversationId]);

    super.dispose();
  }

  Future<void> _loadConversation() async {
    if (_isDisposed) return;
    setState(() => _isLoading = true);

    try {
      final dio = DioClient().dio;

      // Load conversation details
      final convoResponse =
          await dio.get('/conversations/${widget.conversationId}');

      if (_isDisposed) return;

      if (convoResponse.data != null) {
        _conversation = ConversationModel.fromJson(convoResponse.data);

        // Load messages into provider
        if (!_isDisposed) {
          await ref
              .read(chatRealtimeProvider.notifier)
              .loadMessages(widget.conversationId);
        }
      }

      if (mounted && !_isDisposed) {
        setState(() => _isLoading = false);
        _scrollToBottom();

        // Mark as read and send read receipt
        ref
            .read(chatRealtimeProvider.notifier)
            .markConversationAsRead(widget.conversationId);
        ref
            .read(chatRealtimeProvider.notifier)
            .sendReadReceipt(widget.conversationId);
      }
    } on DioException catch (e) {
      print('ERROR - Loading conversation: $e');
      if (mounted && !_isDisposed) {
        AppSnackBar.showError(context,
            e.response?.data['error'] ?? 'Failed to load conversation');
        setState(() => _isLoading = false);
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients && !_isDisposed) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _onTextChanged(String text) {
    if (_isDisposed) return;

    // Send typing indicator with debounce
    _typingDebounce?.cancel();

    if (text.isNotEmpty) {
      ref
          .read(chatRealtimeProvider.notifier)
          .sendTypingIndicator(widget.conversationId, true);

      _typingDebounce = Timer(const Duration(seconds: 3), () {
        if (!_isDisposed) {
          ref
              .read(chatRealtimeProvider.notifier)
              .sendTypingIndicator(widget.conversationId, false);
        }
      });
    } else {
      ref
          .read(chatRealtimeProvider.notifier)
          .sendTypingIndicator(widget.conversationId, false);
    }
  }

  Future<void> _sendMessage() async {
    if (_isDisposed) return;

    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    // Stop typing indicator
    ref
        .read(chatRealtimeProvider.notifier)
        .sendTypingIndicator(widget.conversationId, false);

    setState(() => _isSending = true);
    _messageController.clear();

    // Optimistic update - add message immediately to provider
    final tempMessage = MessageModel(
      id: 'temp_${DateTime.now().millisecondsSinceEpoch}',
      conversationId: widget.conversationId,
      sender: 'human',
      content: text,
      type: 'text',
      createdAt: DateTime.now(),
      deliveryStatus: 'sending',
    );

    if (!_isDisposed) {
      ref
          .read(chatRealtimeProvider.notifier)
          .addMessage(widget.conversationId, tempMessage);
    }
    _scrollToBottom();

    try {
      final dio = DioClient().dio;
      final response = await dio
          .post('/conversations/${widget.conversationId}/messages', data: {
        'content': text,
        'sender': 'human',
        'type': 'text',
      });

      // Replace temp message with real one
      if (response.data != null && !_isDisposed) {
        final realMessage = MessageModel.fromJson(response.data);

        // Get current messages and replace temp with real
        final messages = List<MessageModel>.from(
            ref.read(chatRealtimeProvider).getMessages(widget.conversationId));
        final index = messages.indexWhere((m) => m.id == tempMessage.id);
        if (index != -1) {
          messages[index] = realMessage;
          final currentMessagesMap = Map<String, List<MessageModel>>.from(
              ref.read(chatRealtimeProvider).conversationMessages);
          currentMessagesMap[widget.conversationId] = messages;
          // Note: We're updating state through the notifier would be better,
          // but for now the message is already added
        }
      }
    } on DioException catch (e) {
      print('ERROR - Sending message: $e');
      if (mounted && !_isDisposed) {
        AppSnackBar.showError(
            context, e.response?.data['error'] ?? 'Failed to send message');
        _messageController.text = text;
      }
    } finally {
      if (mounted && !_isDisposed) {
        setState(() => _isSending = false);
      }
    }
  }

  Future<void> _toggleAI() async {
    if (_conversation == null || _isDisposed) return;

    final currentState = _conversation!.aiEnabled;
    final newState = !currentState;

    try {
      final dio = DioClient().dio;
      await dio.patch('/conversations/${widget.conversationId}', data: {
        'ai_enabled': newState,
      });

      if (!_isDisposed) {
        setState(() {
          _conversation = _conversation!.copyWith(aiEnabled: newState);
        });
      }

      if (mounted && !_isDisposed) {
        AppSnackBar.showSuccess(
          context,
          newState ? 'AI Chatbot enabled' : 'AI Chatbot disabled',
        );
      }
    } on DioException catch (e) {
      print('ERROR - Toggling AI: $e');
      if (mounted && !_isDisposed) {
        AppSnackBar.showError(context, 'Failed to update AI settings');
      }
    }
  }

  Future<void> _closeConversation() async {
    if (_isDisposed) return;

    try {
      final dio = DioClient().dio;
      await dio.post('/conversations/${widget.conversationId}/close');

      if (mounted && !_isDisposed) {
        AppSnackBar.showSuccess(context, 'Conversation closed');
        context.pop();
      }
    } on DioException catch (e) {
      print('ERROR - Closing conversation: $e');
      if (mounted && !_isDisposed) {
        AppSnackBar.showError(context, 'Failed to close conversation');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Watch the chat state for messages
    final chatState = ref.watch(chatRealtimeProvider);
    final messages = chatState.getMessages(widget.conversationId);
    final isConnected = chatState.isConnected;
    final isCustomerTyping =
        chatState.typingIndicators[widget.conversationId] ?? false;

    // Auto-scroll when new messages arrive
    if (messages.length > _previousMessageCount) {
      _previousMessageCount = messages.length;
      _scrollToBottom();
    }

    if (_isLoading) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.background,
          title: const Text('Conversation'),
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        titleSpacing: 0,
        title: _buildAppBarTitle(isConnected, isCustomerTyping),
        actions: [
          // AI Toggle Button
          IconButton(
            icon: Icon(
              _conversation?.aiEnabled == true
                  ? Icons.smart_toy
                  : Icons.smart_toy_outlined,
              color: _conversation?.aiEnabled == true
                  ? AppColors.primary
                  : AppColors.textSecondary,
            ),
            tooltip: _conversation?.aiEnabled == true
                ? 'AI Chatbot ON'
                : 'AI Chatbot OFF',
            onPressed: _toggleAI,
          ),
          // More options
          PopupMenuButton<String>(
            icon: Icon(
              Icons.more_vert,
              color: AppColors.textPrimary,
            ),
            onSelected: (value) {
              if (value == 'order' && _conversation?.orderId != null) {
                context.push('/order/${_conversation!.orderId}');
              } else if (value == 'close') {
                _closeConversation();
              }
            },
            itemBuilder: (context) => [
              if (_conversation?.orderId != null)
                const PopupMenuItem(
                  value: 'order',
                  child: Row(
                    children: [
                      Icon(Icons.shopping_bag),
                      SizedBox(width: 8),
                      Text('View Order'),
                    ],
                  ),
                ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'close',
                child: Row(
                  children: [
                    Icon(Icons.check_circle, color: Colors.green),
                    SizedBox(width: 8),
                    Text('Close Conversation'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // AI Status Banner
          _buildAIStatusBanner(),

          // Order Banner
          if (_conversation?.orderId != null) _buildOrderBanner(),

          // Messages
          Expanded(
            child: messages.isEmpty
                ? _buildEmptyMessages()
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(16),
                    itemCount: messages.length + (isCustomerTyping ? 1 : 0),
                    itemBuilder: (context, index) {
                      // Typing indicator at the end
                      if (index == messages.length && isCustomerTyping) {
                        return _buildTypingIndicator();
                      }

                      final message = messages[index];
                      final showDate = index == 0 ||
                          !_isSameDay(
                            messages[index - 1].createdAt,
                            message.createdAt,
                          );

                      // Check if this is the first unread message
                      final showUnreadBanner = _firstUnreadIndex != null &&
                          index == _firstUnreadIndex;

                      return Column(
                        children: [
                          if (showDate) _buildDateDivider(message.createdAt),
                          if (showUnreadBanner) _buildUnreadBanner(),
                          _buildMessageBubble(message),
                        ],
                      );
                    },
                  ),
          ),

          // Message Input
          _buildMessageInput(),
        ],
      ),
    );
  }

  Widget _buildAppBarTitle(bool isConnected, bool isCustomerTyping) {
    return Row(
      children: [
        Stack(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: AppColors.primary.withOpacity(0.1),
              backgroundImage: _conversation?.customerProfilePhoto != null &&
                      _conversation!.customerProfilePhoto!.isNotEmpty
                  ? NetworkImage(_conversation!.customerProfilePhoto!)
                  : null,
              child: _conversation?.customerProfilePhoto == null ||
                      _conversation!.customerProfilePhoto!.isEmpty
                  ? Text(
                      _conversation?.customerName.isNotEmpty == true
                          ? _conversation!.customerName[0].toUpperCase()
                          : '?',
                      style: TextStyle(color: AppColors.primary),
                    )
                  : null,
            ),
            // Online indicator (connection status)
            Positioned(
              bottom: 0,
              right: 0,
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: isConnected ? AppColors.success : AppColors.warning,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _conversation?.customerName ?? 'Customer',
                style: AppTextStyles.bodyMedium,
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
              if (isCustomerTyping)
                Text(
                  'typing...',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.primary,
                    fontStyle: FontStyle.italic,
                  ),
                )
              else
                Text(
                  '${_conversation?.platform ?? 'Chat'}',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textSecondary,
                  ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildUnreadBanner() {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.primary.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.arrow_downward, size: 14, color: AppColors.primary),
          const SizedBox(width: 8),
          Text(
            'New messages',
            style: AppTextStyles.caption.copyWith(
              color: AppColors.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAIStatusBanner() {
    final aiEnabled = _conversation?.aiEnabled ?? true;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: aiEnabled
          ? AppColors.primary.withOpacity(0.1)
          : Colors.orange.withOpacity(0.1),
      child: Row(
        children: [
          Icon(
            aiEnabled ? Icons.smart_toy : Icons.person,
            size: 18,
            color: aiEnabled ? AppColors.primary : Colors.orange,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              aiEnabled
                  ? 'AI Chatbot is responding automatically'
                  : 'AI Chatbot is paused - Human mode',
              style: AppTextStyles.caption.copyWith(
                color: aiEnabled ? AppColors.primary : Colors.orange,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          TextButton(
            onPressed: _toggleAI,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              aiEnabled ? 'Pause' : 'Enable',
              style: AppTextStyles.caption.copyWith(
                color: aiEnabled ? AppColors.primary : Colors.orange,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderBanner() {
    return InkWell(
      onTap: () => context.push('/order/${_conversation!.orderId}'),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        color: AppColors.success.withOpacity(0.1),
        child: Row(
          children: [
            Icon(Icons.shopping_bag, color: AppColors.success, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Order linked to this conversation',
                style: AppTextStyles.body.copyWith(color: AppColors.success),
              ),
            ),
            Icon(Icons.chevron_right, color: AppColors.success),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyMessages() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.chat_bubble_outline,
              size: 48, color: AppColors.textSecondary),
          const SizedBox(height: 16),
          Text(
            'No messages yet',
            style: AppTextStyles.body.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 8),
          Text(
            'Start the conversation!',
            style:
                AppTextStyles.caption.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildTypingIndicator() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: AppColors.divider,
            backgroundImage: _conversation?.customerProfilePhoto != null &&
                    _conversation!.customerProfilePhoto!.isNotEmpty
                ? NetworkImage(_conversation!.customerProfilePhoto!)
                : null,
            child: _conversation?.customerProfilePhoto == null ||
                    _conversation!.customerProfilePhoto!.isEmpty
                ? Text(
                    _conversation?.customerName.isNotEmpty == true
                        ? _conversation!.customerName[0].toUpperCase()
                        : '?',
                    style: AppTextStyles.caption,
                  )
                : null,
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(20).copyWith(
                bottomLeft: const Radius.circular(4),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _TypingDots(),
                const SizedBox(width: 8),
                Text(
                  'typing...',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textSecondary,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateDivider(DateTime date) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(
        children: [
          const Expanded(child: Divider()),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              _formatDate(date),
              style: AppTextStyles.caption.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          const Expanded(child: Divider()),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(MessageModel message) {
    final isFromCustomer = message.isFromCustomer;
    final isSending = message.deliveryStatus == 'sending';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment:
            isFromCustomer ? MainAxisAlignment.start : MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (isFromCustomer) ...[
            CircleAvatar(
              radius: 16,
              backgroundColor: AppColors.divider,
              backgroundImage: _conversation?.customerProfilePhoto != null &&
                      _conversation!.customerProfilePhoto!.isNotEmpty
                  ? NetworkImage(_conversation!.customerProfilePhoto!)
                  : null,
              child: _conversation?.customerProfilePhoto == null ||
                      _conversation!.customerProfilePhoto!.isEmpty
                  ? Text(
                      _conversation?.customerName.isNotEmpty == true
                          ? _conversation!.customerName[0].toUpperCase()
                          : '?',
                      style: AppTextStyles.caption,
                    )
                  : null,
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Opacity(
              opacity: isSending ? 0.6 : 1.0,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: isFromCustomer
                      ? AppColors.surface
                      : message.isAiGenerated
                          ? AppColors.primary.withOpacity(0.1)
                          : AppColors.primary,
                  borderRadius: BorderRadius.circular(20).copyWith(
                    bottomLeft:
                        isFromCustomer ? const Radius.circular(4) : null,
                    bottomRight:
                        !isFromCustomer ? const Radius.circular(4) : null,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 5,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Sender label
                    if (!isFromCustomer)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            message.isAiGenerated
                                ? Icons.smart_toy
                                : Icons.person,
                            size: 14,
                            color: message.isAiGenerated
                                ? AppColors.primary
                                : Colors.white,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            message.isAiGenerated ? 'AI Response' : 'You',
                            style: AppTextStyles.caption.copyWith(
                              color: message.isAiGenerated
                                  ? AppColors.primary
                                  : Colors.white.withOpacity(0.8),
                            ),
                          ),
                        ],
                      ),
                    if (!isFromCustomer) const SizedBox(height: 4),

                    // Message content
                    Text(
                      message.content,
                      style: AppTextStyles.body.copyWith(
                        color: isFromCustomer || message.isAiGenerated
                            ? AppColors.textPrimary
                            : Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),

                    // Message metadata with read receipt
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          DateFormat('h:mm a').format(message.createdAt),
                          style: AppTextStyles.caption.copyWith(
                            color: isFromCustomer || message.isAiGenerated
                                ? AppColors.textSecondary
                                : Colors.white.withOpacity(0.7),
                            fontSize: 10,
                          ),
                        ),
                        // Delivery status / Read receipt
                        if (!isFromCustomer) ...[
                          const SizedBox(width: 4),
                          Icon(
                            _getDeliveryIcon(message.deliveryStatus ?? 'sent'),
                            size: 14,
                            color: message.deliveryStatus == 'read'
                                ? AppColors.primary
                                : (isFromCustomer || message.isAiGenerated
                                    ? AppColors.textSecondary
                                    : Colors.white.withOpacity(0.7)),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (!isFromCustomer) ...[
            const SizedBox(width: 8),
            if (message.isAiGenerated)
              Icon(Icons.smart_toy, size: 20, color: AppColors.primary)
            else
              CircleAvatar(
                radius: 16,
                backgroundColor: AppColors.primary,
                child: isSending
                    ? const SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.person, size: 16, color: Colors.white),
              ),
          ],
        ],
      ),
    );
  }

  IconData _getDeliveryIcon(String status) {
    switch (status) {
      case 'sending':
        return Icons.access_time;
      case 'sent':
        return Icons.check;
      case 'delivered':
        return Icons.done_all;
      case 'read':
        return Icons.done_all;
      case 'failed':
        return Icons.error_outline;
      default:
        return Icons.check;
    }
  }

  Widget _buildMessageInput() {
    return Container(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 12,
        bottom: MediaQuery.of(context).padding.bottom + 12,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _messageController,
              onChanged: _onTextChanged,
              decoration: InputDecoration(
                hintText: 'Type a message...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
                filled: true,
                fillColor: AppColors.background,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
              ),
              maxLines: 3,
              minLines: 1,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _sendMessage(),
            ),
          ),
          const SizedBox(width: 12),
          FloatingActionButton(
            mini: true,
            onPressed: _isSending ? null : _sendMessage,
            backgroundColor: AppColors.primary,
            child: _isSending
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.send, color: Colors.white),
          ),
        ],
      ),
    );
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    if (_isSameDay(date, now)) return 'Today';
    if (_isSameDay(date, now.subtract(const Duration(days: 1)))) {
      return 'Yesterday';
    }
    return DateFormat('MMM d, yyyy').format(date);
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
                width: 6,
                height: 6,
                margin: const EdgeInsets.symmetric(horizontal: 1),
                decoration: BoxDecoration(
                  color: AppColors.textSecondary,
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
