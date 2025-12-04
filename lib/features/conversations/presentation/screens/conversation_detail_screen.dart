import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:dio/dio.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../shared/widgets/app_snackbar.dart';
import '../../data/models/conversation_model.dart';

class ConversationDetailScreen extends StatefulWidget {
  final String conversationId;

  const ConversationDetailScreen({super.key, required this.conversationId});

  @override
  State<ConversationDetailScreen> createState() =>
      _ConversationDetailScreenState();
}

class _ConversationDetailScreenState extends State<ConversationDetailScreen> {
  bool _isLoading = true;
  ConversationModel? _conversation;
  List<MessageModel> _messages = [];
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _isSending = false;

  @override
  void initState() {
    super.initState();
    _loadConversation();
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadConversation() async {
    setState(() => _isLoading = true);
    try {
      final dio = DioClient().dio;

      // Load conversation details
      final convoResponse =
          await dio.get('/conversations/${widget.conversationId}');
      if (convoResponse.data != null) {
        _conversation = ConversationModel.fromJson(convoResponse.data);
      }

      // Load messages
      final messagesResponse =
          await dio.get('/conversations/${widget.conversationId}/messages');
      if (messagesResponse.data != null &&
          messagesResponse.data['data'] != null) {
        final data = messagesResponse.data['data'] as List;
        _messages = data.map((json) => MessageModel.fromJson(json)).toList();
      }

      if (mounted) {
        setState(() => _isLoading = false);
        _scrollToBottom();
      }
    } on DioException catch (e) {
      print('ERROR - Loading conversation: $e');
      if (mounted) {
        AppSnackBar.showError(context,
            e.response?.data['error'] ?? 'Failed to load conversation');
        setState(() => _isLoading = false);
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    setState(() => _isSending = true);
    _messageController.clear();

    try {
      final dio = DioClient().dio;
      await dio.post('/conversations/${widget.conversationId}/messages', data: {
        'content': text,
      });

      // Reload messages
      await _loadConversation();
    } on DioException catch (e) {
      print('ERROR - Sending message: $e');
      if (mounted) {
        AppSnackBar.showError(
            context, e.response?.data['error'] ?? 'Failed to send message');
        _messageController.text = text; // Restore message
      }
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  Future<void> _toggleAI() async {
    try {
      final dio = DioClient().dio;
      await dio.patch('/conversations/${widget.conversationId}', data: {
        'ai_enabled': !(_conversation?.aiEnabled ?? true),
      });

      if (mounted) {
        final newState = !(_conversation?.aiEnabled ?? true);
        AppSnackBar.showSuccess(context,
            newState ? 'AI enabled' : 'AI disabled - You\'re in control');
        _loadConversation();
      }
    } on DioException catch (e) {
      print('ERROR - Toggling AI: $e');
      if (mounted) {
        AppSnackBar.showError(context, 'Failed to update AI settings');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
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
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: AppColors.primary.withOpacity(0.1),
              child: Text(
                _conversation?.customerName.isNotEmpty == true
                    ? _conversation!.customerName[0].toUpperCase()
                    : '?',
                style: TextStyle(color: AppColors.primary),
              ),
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
                  ),
                  Text(
                    _conversation?.platform ?? 'Chat',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          // AI Toggle
          IconButton(
            icon: Icon(
              _conversation?.aiEnabled == true
                  ? Icons.smart_toy
                  : Icons.smart_toy_outlined,
              color: _conversation?.aiEnabled == true
                  ? AppColors.primary
                  : AppColors.textSecondary,
            ),
            onPressed: _toggleAI,
            tooltip: _conversation?.aiEnabled == true
                ? 'AI is responding'
                : 'AI is paused',
          ),
          // More options
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'order' && _conversation?.orderId != null) {
                context.push('/orders/${_conversation!.orderId}');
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
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // Order Banner (if exists)
          if (_conversation?.orderId != null) _buildOrderBanner(),

          // Messages
          Expanded(
            child: _messages.isEmpty
                ? _buildEmptyMessages()
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(16),
                    itemCount: _messages.length,
                    itemBuilder: (context, index) {
                      final message = _messages[index];
                      final showDate = index == 0 ||
                          !_isSameDay(
                            _messages[index - 1].createdAt,
                            message.createdAt,
                          );
                      return Column(
                        children: [
                          if (showDate) _buildDateDivider(message.createdAt),
                          _buildMessageBubble(message),
                        ],
                      );
                    },
                  ),
          ),

          // AI Status
          if (_conversation?.aiEnabled == true)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: AppColors.primary.withOpacity(0.1),
              child: Row(
                children: [
                  Icon(Icons.smart_toy, size: 18, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Text(
                    'AI is handling this conversation',
                    style: AppTextStyles.small.copyWith(
                      color: AppColors.primary,
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: _toggleAI,
                    child: const Text('Take Over'),
                  ),
                ],
              ),
            ),

          // Message Input
          _buildMessageInput(),
        ],
      ),
    );
  }

  Widget _buildOrderBanner() {
    return InkWell(
      onTap: () => context.push('/orders/${_conversation!.orderId}'),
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
              child: Text(
                _conversation?.customerName.isNotEmpty == true
                    ? _conversation!.customerName[0].toUpperCase()
                    : '?',
                style: AppTextStyles.caption,
              ),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: isFromCustomer
                    ? AppColors.surface
                    : message.isAiGenerated
                        ? AppColors.primary.withOpacity(0.1)
                        : AppColors.primary,
                borderRadius: BorderRadius.circular(20).copyWith(
                  bottomLeft: isFromCustomer ? const Radius.circular(4) : null,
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
                  if (message.isAiGenerated && !isFromCustomer)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.smart_toy,
                          size: 14,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'AI Response',
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  if (message.isAiGenerated && !isFromCustomer)
                    const SizedBox(height: 4),
                  Text(
                    message.content,
                    style: AppTextStyles.body.copyWith(
                      color: isFromCustomer || message.isAiGenerated
                          ? AppColors.textPrimary
                          : Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    DateFormat('h:mm a').format(message.createdAt),
                    style: AppTextStyles.caption.copyWith(
                      color: isFromCustomer || message.isAiGenerated
                          ? AppColors.textSecondary
                          : Colors.white.withOpacity(0.7),
                      fontSize: 10,
                    ),
                  ),
                ],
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
                child: const Icon(Icons.person, size: 16, color: Colors.white),
              ),
          ],
        ],
      ),
    );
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
