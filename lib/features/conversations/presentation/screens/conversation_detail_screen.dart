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

      // Load conversation details (includes messages)
      final convoResponse =
          await dio.get('/conversations/${widget.conversationId}');
      if (convoResponse.data != null) {
        _conversation = ConversationModel.fromJson(convoResponse.data);

        // Messages may be included in the response
        if (convoResponse.data['messages'] != null) {
          final messagesData = convoResponse.data['messages'] as List;
          _messages =
              messagesData.map((json) => MessageModel.fromJson(json)).toList();
        }
      }

      // If no messages were included, load them separately
      if (_messages.isEmpty) {
        final messagesResponse =
            await dio.get('/conversations/${widget.conversationId}/messages');
        if (messagesResponse.data != null &&
            messagesResponse.data['data'] != null) {
          final data = messagesResponse.data['data'] as List;
          _messages = data.map((json) => MessageModel.fromJson(json)).toList();
        }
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
      // Human intervention message - sent as 'human' sender
      await dio.post('/conversations/${widget.conversationId}/messages', data: {
        'content': text,
        'sender': 'human',
        'type': 'text',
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

  Future<void> _updateState(String newState) async {
    try {
      final dio = DioClient().dio;
      await dio.patch('/conversations/${widget.conversationId}', data: {
        'state': newState,
      });

      if (mounted) {
        AppSnackBar.showSuccess(context, 'Conversation updated');
        _loadConversation();
      }
    } on DioException catch (e) {
      print('ERROR - Updating state: $e');
      if (mounted) {
        AppSnackBar.showError(context, 'Failed to update conversation');
      }
    }
  }

  Future<void> _closeConversation() async {
    try {
      final dio = DioClient().dio;
      await dio.post('/conversations/${widget.conversationId}/close');

      if (mounted) {
        AppSnackBar.showSuccess(context, 'Conversation closed');
        context.pop();
      }
    } on DioException catch (e) {
      print('ERROR - Closing conversation: $e');
      if (mounted) {
        AppSnackBar.showError(context, 'Failed to close conversation');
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
              backgroundImage: _conversation?.customerProfilePhoto != null
                  ? NetworkImage(_conversation!.customerProfilePhoto!)
                  : null,
              child: _conversation?.customerProfilePhoto == null
                  ? Text(
                      _conversation?.customerName.isNotEmpty == true
                          ? _conversation!.customerName[0].toUpperCase()
                          : '?',
                      style: TextStyle(color: AppColors.primary),
                    )
                  : null,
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
                  Row(
                    children: [
                      Text(
                        '${_conversation?.platformIcon ?? ''} ${_conversation?.platform ?? 'Chat'}',
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      if (_conversation?.detectedLanguage != null) ...[
                        const Text(' • '),
                        Text(
                          _conversation!.detectedLanguage!.toUpperCase(),
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          // State/Status indicator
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
              } else if (value.startsWith('state_')) {
                _updateState(value.replaceFirst('state_', ''));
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
              PopupMenuItem(
                enabled: false,
                child: Text(
                  'Change State',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const PopupMenuItem(
                value: 'state_interested',
                child: Text('→ Interested'),
              ),
              const PopupMenuItem(
                value: 'state_collecting_info',
                child: Text('→ Collecting Info'),
              ),
              const PopupMenuItem(
                value: 'state_order_created',
                child: Text('→ Order Created'),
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
          // State Banner
          _buildStateBanner(),

          // Order Banner (if exists)
          if (_conversation?.orderId != null) _buildOrderBanner(),

          // Customer Info Card
          if (_conversation?.customerPhone != null ||
              _conversation?.customerAddress != null)
            _buildCustomerInfoCard(),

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

          // Message Input
          _buildMessageInput(),
        ],
      ),
    );
  }

  Widget _buildStateBanner() {
    final state = _conversation?.state ?? 'new';
    final stateLabel = _conversation?.stateLabel ?? 'New';

    Color bgColor;
    Color textColor;
    IconData icon;

    switch (state) {
      case 'interested':
        bgColor = Colors.purple.withOpacity(0.1);
        textColor = Colors.purple;
        icon = Icons.star;
        break;
      case 'collecting_info':
        bgColor = Colors.indigo.withOpacity(0.1);
        textColor = Colors.indigo;
        icon = Icons.edit_note;
        break;
      case 'order_created':
      case 'payment_sent':
        bgColor = Colors.teal.withOpacity(0.1);
        textColor = Colors.teal;
        icon = Icons.shopping_cart;
        break;
      case 'paid':
      case 'delivering':
      case 'completed':
        bgColor = AppColors.success.withOpacity(0.1);
        textColor = AppColors.success;
        icon = Icons.check_circle;
        break;
      case 'cancelled':
      case 'abandoned':
        bgColor = AppColors.error.withOpacity(0.1);
        textColor = AppColors.error;
        icon = Icons.cancel;
        break;
      default:
        bgColor = Colors.blue.withOpacity(0.1);
        textColor = Colors.blue;
        icon = Icons.chat;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: bgColor,
      child: Row(
        children: [
          Icon(icon, size: 18, color: textColor),
          const SizedBox(width: 8),
          Text(
            'State: $stateLabel',
            style: AppTextStyles.bodyMedium.copyWith(color: textColor),
          ),
          if (_conversation?.lastIntent != null) ...[
            const Spacer(),
            Text(
              'Intent: ${_conversation!.lastIntent}',
              style: AppTextStyles.caption.copyWith(color: textColor),
            ),
          ],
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

  Widget _buildCustomerInfoCard() {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Customer Info',
            style: AppTextStyles.caption.copyWith(
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          if (_conversation?.customerPhone != null)
            Row(
              children: [
                Icon(Icons.phone, size: 16, color: AppColors.textSecondary),
                const SizedBox(width: 8),
                Text(_conversation!.customerPhone!),
              ],
            ),
          if (_conversation?.customerAddress != null) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(Icons.location_on,
                    size: 16, color: AppColors.textSecondary),
                const SizedBox(width: 8),
                Expanded(child: Text(_conversation!.customerAddress!)),
              ],
            ),
          ],
        ],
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
              backgroundImage: _conversation?.customerProfilePhoto != null
                  ? NetworkImage(_conversation!.customerProfilePhoto!)
                  : null,
              child: _conversation?.customerProfilePhoto == null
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
                  // Sender label for non-customer messages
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

                  // Message metadata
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
                      // Delivery status for outgoing messages
                      if (!isFromCustomer &&
                          message.deliveryStatus != null) ...[
                        const SizedBox(width: 4),
                        Icon(
                          _getDeliveryIcon(message.deliveryStatus!),
                          size: 12,
                          color: isFromCustomer || message.isAiGenerated
                              ? AppColors.textSecondary
                              : Colors.white.withOpacity(0.7),
                        ),
                      ],
                    ],
                  ),

                  // Intent badge for customer messages
                  if (isFromCustomer && message.detectedIntent != null) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        message.detectedIntent!.replaceAll('_', ' '),
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.primary,
                          fontSize: 10,
                        ),
                      ),
                    ),
                  ],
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

  IconData _getDeliveryIcon(String status) {
    switch (status) {
      case 'sent':
        return Icons.check;
      case 'delivered':
        return Icons.done_all;
      case 'read':
        return Icons.done_all; // Could use different color
      case 'failed':
        return Icons.error_outline;
      default:
        return Icons.schedule;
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
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Human takeover notice
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: Colors.orange.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, size: 16, color: Colors.orange),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Your message will be sent as human response (AI will be paused)',
                    style: AppTextStyles.caption.copyWith(color: Colors.orange),
                  ),
                ),
              ],
            ),
          ),
          Row(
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
