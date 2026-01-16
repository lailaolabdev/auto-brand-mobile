import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../shared/models/post_model.dart';
import '../../../../shared/widgets/fullscreen_image_viewer.dart';
import '../../data/repositories/post_review_repository.dart';

/// Chat-based content regeneration screen
/// Allows users to chat with AI to refine their post content
class PostChatScreen extends StatefulWidget {
  final String postId;
  final Post? initialPost;

  const PostChatScreen({
    super.key,
    required this.postId,
    this.initialPost,
  });

  @override
  State<PostChatScreen> createState() => _PostChatScreenState();
}

class _PostChatScreenState extends State<PostChatScreen> {
  final PostReviewRepository _repository = PostReviewRepository();
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _focusNode = FocusNode();

  Post? _post;
  List<ChatConversation> _conversations = [];
  List<QuickActionItem> _quickActions = [];
  bool _isLoading = true;
  bool _isSending = false;
  String? _error;
  
  // Track selected quick actions
  final Set<String> _selectedQuickActionIds = {};

  @override
  void initState() {
    super.initState();
    _post = widget.initialPost;
    _loadChatHistory();
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _loadChatHistory() async {
    try {
      setState(() {
        _isLoading = true;
        _error = null;
      });

      final response = await _repository.getChatHistory(widget.postId);
      
      setState(() {
        _post = response.post;
        _conversations = response.conversations;
        _quickActions = response.quickActions;
        _isLoading = false;
      });

      _scrollToBottom();
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  /// Build the combined message from selected quick actions and manual input
  String _buildCombinedMessage() {
    final List<String> parts = [];
    
    // Add selected quick action prompts
    for (final action in _quickActions) {
      if (_selectedQuickActionIds.contains(action.id)) {
        parts.add(action.promptHint);
      }
    }
    
    // Add manual text if any
    final manualText = _messageController.text.trim();
    if (manualText.isNotEmpty) {
      parts.add(manualText);
    }
    
    return parts.join(', ');
  }

  /// Clear all selections after sending
  void _clearSelections() {
    setState(() {
      _selectedQuickActionIds.clear();
    });
    _messageController.clear();
  }

  /// Toggle quick action selection
  void _toggleQuickAction(QuickActionItem action) {
    setState(() {
      if (_selectedQuickActionIds.contains(action.id)) {
        _selectedQuickActionIds.remove(action.id);
      } else {
        _selectedQuickActionIds.add(action.id);
      }
    });
  }

  /// Check if there's anything to send
  bool get _canSend {
    return _selectedQuickActionIds.isNotEmpty || 
           _messageController.text.trim().isNotEmpty;
  }

  Future<void> _sendMessage(String message) async {
    if (message.trim().isEmpty || _isSending) return;

    final userMessage = message.trim();
    _clearSelections();

    // Add optimistic user message
    final tempUserConv = ChatConversation(
      id: 'temp_user_${DateTime.now().millisecondsSinceEpoch}',
      postId: widget.postId,
      role: 'user',
      message: userMessage,
      createdAt: DateTime.now(),
    );

    setState(() {
      _conversations.add(tempUserConv);
      _isSending = true;
    });

    _scrollToBottom();

    try {
      print('📤 [POST_CHAT] Sending regeneration request...');
      final response = await _repository.sendChatMessage(
        widget.postId,
        userMessage,
      );
      print('📥 [POST_CHAT] Received response - textChanged: ${response.textChanged}, imageChanged: ${response.imageChanged}');
      print('📥 [POST_CHAT] AI response has caption: ${response.aiResponse.generatedCaption != null}');
      print('📥 [POST_CHAT] AI response has image: ${response.aiResponse.generatedImageUrl != null}');
      print('📥 [POST_CHAT] Updated post caption length: ${response.post.caption.length}');

      if (!mounted) return;
      
      setState(() {
        // Remove temp message and add real ones
        _conversations.removeLast();
        _conversations.add(response.userMessage);
        _conversations.add(response.aiResponse);
        _post = response.post;
        _isSending = false;
      });

      // Ensure scroll happens after state update renders
      await Future.delayed(const Duration(milliseconds: 100));
      _scrollToBottom();
      
      // Show success feedback
      if (mounted && (response.textChanged || response.imageChanged)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.white, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    response.textChanged && response.imageChanged
                        ? '✅ ອັບເດດຂໍ້ຄວາມ ແລະ ຮູບພາບແລ້ວ!'
                        : response.textChanged
                            ? '✅ ອັບເດດຂໍ້ຄວາມແລ້ວ!'
                            : '✅ ອັບເດດຮູບພາບແລ້ວ!',
                  ),
                ),
              ],
            ),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      print('❌ [POST_CHAT] Error: $e');
      if (!mounted) return;
      
      setState(() {
        // Remove temp message on error
        _conversations.removeLast();
        _isSending = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: AppColors.error,
        ),
      );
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

  void _handleApprove() async {
    if (_post == null) return;

    try {
      await _repository.approvePost(widget.postId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ ອະນຸມັດໂພສສຳເລັດແລ້ວ!'),
            backgroundColor: Colors.green,
          ),
        );
        context.pop(true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('AI Content Assistant'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        actions: [
          if (_post != null && _post!.approvalStatus != 'approved')
            TextButton.icon(
              onPressed: _handleApprove,
              icon: const Icon(Icons.check, size: 20),
              label: const Text('ອະນຸມັດ'),
              style: TextButton.styleFrom(
                foregroundColor: Colors.green,
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          // Content preview (collapsible)
          if (_post != null) _buildContentPreview(),

          // Chat messages
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? _buildErrorState()
                    : _buildChatMessages(),
          ),

          // Quick actions
          if (_quickActions.isNotEmpty && !_isSending)
            _buildQuickActions(),

          // Message input
          _buildMessageInput(),
        ],
      ),
    );
  }

  Widget _buildContentPreview() {
    return GestureDetector(
      onTap: () => _showFullPostDetail(),
      child: Container(
        margin: const EdgeInsets.all(12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.divider),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image thumbnail - tappable for zoom
            if (_post!.imageUrl != null)
              GestureDetector(
                onTap: () => _openImageViewer(_post!.imageUrl!, _post!.caption),
                child: Hero(
                  tag: 'post_image_${_post!.id}',
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: CachedNetworkImage(
                      imageUrl: _post!.imageUrl!,
                      width: 80,
                      height: 80,
                      fit: BoxFit.cover,
                      placeholder: (_, __) => Container(
                        width: 80,
                        height: 80,
                        color: AppColors.divider,
                        child: const Icon(Icons.image, color: AppColors.textSecondary),
                      ),
                      errorWidget: (_, __, ___) => Container(
                        width: 80,
                        height: 80,
                        color: AppColors.divider,
                        child: const Icon(Icons.broken_image, color: AppColors.textSecondary),
                      ),
                    ),
                  ),
                ),
              ),
            
            if (_post!.imageUrl != null) const SizedBox(width: 12),

            // Caption preview
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'ຂໍ້ຄວາມປັດຈຸບັນ:',
                        style: AppTextStyles.small.copyWith(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const Spacer(),
                      Icon(
                        Icons.open_in_full,
                        size: 16,
                        color: AppColors.textSecondary,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _post!.caption,
                    style: AppTextStyles.body,
                    maxLines: 6, // Show 4-5 lines + hashtags
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Open image in fullscreen viewer with zoom
  void _openImageViewer(String imageUrl, [String? caption]) {
    FullscreenImageViewer.show(
      context,
      imageUrl: imageUrl,
      heroTag: 'post_image_${_post?.id ?? 'generated'}',
      caption: caption,
    );
  }

  /// Show full post detail in a bottom sheet
  void _showFullPostDetail() {
    if (_post == null) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _buildFullDetailSheet(),
    );
  }

  Widget _buildFullDetailSheet() {
    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            children: [
              // Handle bar
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.divider,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              // Header
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Text(
                      'ລາຍລະອຽດໂພສ',
                      style: AppTextStyles.h3,
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              // Content
              Expanded(
                child: SingleChildScrollView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Full image with tap to zoom
                      if (_post!.imageUrl != null) ...[
                        GestureDetector(
                          onTap: () {
                            Navigator.of(context).pop(); // Close bottom sheet
                            _openImageViewer(_post!.imageUrl!, _post!.caption);
                          },
                          child: Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: CachedNetworkImage(
                                  imageUrl: _post!.imageUrl!,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                  placeholder: (_, __) => Container(
                                    height: 250,
                                    color: AppColors.divider,
                                    child: const Center(
                                      child: CircularProgressIndicator(),
                                    ),
                                  ),
                                  errorWidget: (_, __, ___) => Container(
                                    height: 250,
                                    color: AppColors.divider,
                                    child: const Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.broken_image, size: 48, color: Colors.grey),
                                        SizedBox(height: 8),
                                        Text('ບໍ່ສາມາດໂຫຼດຮູບໄດ້'),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              // Zoom icon overlay
                              Positioned(
                                right: 8,
                                bottom: 8,
                                child: Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: Colors.black54,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.zoom_in, color: Colors.white, size: 18),
                                      SizedBox(width: 4),
                                      Text(
                                        'ແຕະເພື່ອຂະຫຍາຍ',
                                        style: TextStyle(color: Colors.white, fontSize: 12),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      // Full caption
                      Text(
                        'ຂໍ້ຄວາມ:',
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.divider),
                        ),
                        child: SelectableText(
                          _post!.caption,
                          style: AppTextStyles.body,
                        ),
                      ),
                      const SizedBox(height: 24),
                      // Copy button
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () {
                            // Copy caption to clipboard
                            _copyToClipboard(_post!.caption);
                          },
                          icon: const Icon(Icons.copy),
                          label: const Text('ຄັດລອກຂໍ້ຄວາມ'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _copyToClipboard(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('✅ ຄັດລອກແລ້ວ'),
        duration: Duration(seconds: 1),
      ),
    );
  }

  /// Show full detail of generated content from AI response
  void _showGeneratedContentDetail(ChatConversation conversation) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.8,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (context, scrollController) {
          return Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Column(
              children: [
                // Handle bar
                Container(
                  margin: const EdgeInsets.only(top: 12),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.divider,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                // Header
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Text(
                        'ເນື້ອຫາທີ່ສ້າງໃໝ່',
                        style: AppTextStyles.h3,
                      ),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                // Content
                Expanded(
                  child: SingleChildScrollView(
                    controller: scrollController,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Full image with tap to zoom
                        if (conversation.generatedImageUrl != null) ...[
                          GestureDetector(
                            onTap: () {
                              Navigator.of(context).pop(); // Close bottom sheet
                              _openImageViewer(
                                conversation.generatedImageUrl!,
                                conversation.generatedCaption,
                              );
                            },
                            child: Stack(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: CachedNetworkImage(
                                    imageUrl: conversation.generatedImageUrl!,
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                    placeholder: (_, __) => Container(
                                      height: 250,
                                      color: AppColors.divider,
                                      child: const Center(
                                        child: CircularProgressIndicator(),
                                      ),
                                    ),
                                    errorWidget: (_, __, ___) => Container(
                                      height: 250,
                                      color: AppColors.divider,
                                      child: const Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Icon(Icons.broken_image, size: 48, color: Colors.grey),
                                          SizedBox(height: 8),
                                          Text('ບໍ່ສາມາດໂຫຼດຮູບໄດ້'),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                // Zoom icon overlay
                                Positioned(
                                  right: 8,
                                  bottom: 8,
                                  child: Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: Colors.black54,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.zoom_in, color: Colors.white, size: 18),
                                        SizedBox(width: 4),
                                        Text(
                                          'ແຕະເພື່ອຂະຫຍາຍ',
                                          style: TextStyle(color: Colors.white, fontSize: 12),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                        // Full caption
                        if (conversation.generatedCaption != null) ...[
                          Text(
                            'ຂໍ້ຄວາມໃໝ່:',
                            style: AppTextStyles.bodyMedium.copyWith(
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.background,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.divider),
                            ),
                            child: SelectableText(
                              conversation.generatedCaption!,
                              style: AppTextStyles.body,
                            ),
                          ),
                          const SizedBox(height: 16),
                          // Copy button
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: () {
                                _copyToClipboard(conversation.generatedCaption!);
                              },
                              icon: const Icon(Icons.copy),
                              label: const Text('ຄັດລອກຂໍ້ຄວາມ'),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.error_outline, size: 48, color: AppColors.error),
          const SizedBox(height: 16),
          Text(_error!, style: AppTextStyles.body),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _loadChatHistory,
            child: const Text('ລອງໃໝ່'),
          ),
        ],
      ),
    );
  }

  Widget _buildChatMessages() {
    if (_conversations.isEmpty) {
      return _buildWelcomeMessage();
    }

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      itemCount: _conversations.length + (_isSending ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == _conversations.length && _isSending) {
          return _buildTypingIndicator();
        }
        return _buildMessageBubble(_conversations[index]);
      },
    );
  }

  Widget _buildWelcomeMessage() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.smart_toy_outlined,
              size: 40,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'AI Content Assistant',
            style: AppTextStyles.h3,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Text(
            'ບອກຂ້ອຍວ່າທ່ານຕ້ອງການປ່ຽນແປງຫຍັງ\nຕົວຢ່າງ: "ເພີ່ມລາຄາ", "ເພີ່ມ hashtag", "ປ່ຽນຮູບ"',
            style: AppTextStyles.body.copyWith(
              color: AppColors.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(ChatConversation conversation) {
    final isUser = conversation.isUser;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // AI avatar
          if (!isUser) ...[
            CircleAvatar(
              radius: 16,
              backgroundColor: AppColors.primary.withOpacity(0.1),
              child: Icon(
                Icons.smart_toy,
                size: 18,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 8),
          ],

          // Message bubble
          Flexible(
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.75,
              ),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isUser ? AppColors.primary : AppColors.surface,
                borderRadius: BorderRadius.circular(16).copyWith(
                  bottomRight: isUser ? const Radius.circular(4) : null,
                  bottomLeft: !isUser ? const Radius.circular(4) : null,
                ),
                border: isUser ? null : Border.all(color: AppColors.divider),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    conversation.message,
                    style: AppTextStyles.body.copyWith(
                      color: isUser ? Colors.white : AppColors.textPrimary,
                    ),
                  ),

                  // Show generated content preview for AI responses - tappable
                  if (conversation.hasGeneratedContent) ...[
                    const SizedBox(height: 12),
                    GestureDetector(
                      onTap: () => _showGeneratedContentDetail(conversation),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.divider),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (conversation.generatedImageUrl != null) ...[
                              GestureDetector(
                                onTap: () => _openImageViewer(
                                  conversation.generatedImageUrl!,
                                  conversation.generatedCaption,
                                ),
                                child: Stack(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(6),
                                      child: CachedNetworkImage(
                                        imageUrl: conversation.generatedImageUrl!,
                                        height: 120,
                                        width: double.infinity,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                    Positioned(
                                      right: 4,
                                      bottom: 4,
                                      child: Container(
                                        padding: const EdgeInsets.all(4),
                                        decoration: BoxDecoration(
                                          color: Colors.black54,
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: const Icon(
                                          Icons.zoom_in,
                                          color: Colors.white,
                                          size: 16,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 8),
                            ],
                            if (conversation.generatedCaption != null) ...[
                              Text(
                                conversation.generatedCaption!,
                                style: AppTextStyles.small,
                                maxLines: 8, // Show full professional caption
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Text(
                                    'ແຕະເບິ່ງລາຍລະອຽດ',
                                    style: AppTextStyles.small.copyWith(
                                      color: AppColors.primary,
                                      fontSize: 10,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(
                                    Icons.open_in_full,
                                    size: 12,
                                    color: AppColors.primary,
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],

                  // Processing time for AI responses
                  if (!isUser && conversation.processingTimeMs != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      '⚡ ${(conversation.processingTimeMs! / 1000).toStringAsFixed(1)}s',
                      style: AppTextStyles.small.copyWith(
                        color: AppColors.textSecondary,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // User avatar
          if (isUser) ...[
            const SizedBox(width: 8),
            CircleAvatar(
              radius: 16,
              backgroundColor: AppColors.primary,
              child: const Icon(
                Icons.person,
                size: 18,
                color: Colors.white,
              ),
            ),
          ],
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
            backgroundColor: AppColors.primary.withOpacity(0.1),
            child: Icon(
              Icons.smart_toy,
              size: 18,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16).copyWith(
                bottomLeft: const Radius.circular(4),
              ),
              border: Border.all(color: AppColors.divider),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildDot(0),
                _buildDot(1),
                _buildDot(2),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDot(int index) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 600 + (index * 200)),
      builder: (context, value, child) {
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 2),
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: AppColors.textSecondary.withOpacity(0.3 + (value * 0.7)),
            shape: BoxShape.circle,
          ),
        );
      },
    );
  }

  Widget _buildQuickActions() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: _quickActions.map((action) {
            final isSelected = _selectedQuickActionIds.contains(action.id);
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterChip(
                avatar: Text(action.icon, style: const TextStyle(fontSize: 16)),
                label: Text(action.labelLao),
                selected: isSelected,
                onSelected: (_) => _toggleQuickAction(action),
                backgroundColor: AppColors.surface,
                selectedColor: AppColors.primary.withOpacity(0.2),
                labelStyle: AppTextStyles.small.copyWith(
                  color: isSelected ? AppColors.primary : AppColors.textPrimary,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                ),
                side: BorderSide(
                  color: isSelected ? AppColors.primary : AppColors.divider,
                  width: isSelected ? 1.5 : 1.0,
                ),
                checkmarkColor: AppColors.primary,
                showCheckmark: isSelected,
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  /// Handle send button press - combines quick actions + manual text
  void _handleSendPressed() {
    if (_isSending) return;
    
    final combinedMessage = _buildCombinedMessage();
    if (combinedMessage.isNotEmpty) {
      _sendMessage(combinedMessage);
    }
  }

  Widget _buildMessageInput() {
    return Container(
      padding: EdgeInsets.only(
        left: 12,
        right: 12,
        top: 8,
        bottom: MediaQuery.of(context).padding.bottom + 8,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(
          top: BorderSide(color: AppColors.divider),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Show selected quick actions preview
          if (_selectedQuickActionIds.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.only(bottom: 8),
              child: Wrap(
                spacing: 4,
                runSpacing: 4,
                children: _quickActions
                    .where((a) => _selectedQuickActionIds.contains(a.id))
                    .map((action) => Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.primary.withOpacity(0.3),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(action.icon, style: const TextStyle(fontSize: 12)),
                              const SizedBox(width: 4),
                              Text(
                                action.labelLao,
                                style: AppTextStyles.small.copyWith(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(width: 4),
                              GestureDetector(
                                onTap: () => _toggleQuickAction(action),
                                child: Icon(
                                  Icons.close,
                                  size: 14,
                                  color: AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                        ))
                    .toList(),
              ),
            ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _messageController,
                  focusNode: _focusNode,
                  decoration: InputDecoration(
                    hintText: 'ພິມຂໍ້ຄວາມ...',
                    hintStyle: AppTextStyles.body.copyWith(
                      color: AppColors.textSecondary,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide(color: AppColors.divider),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide(color: AppColors.divider),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide(color: AppColors.primary),
                    ),
                    filled: true,
                    fillColor: AppColors.background,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                  ),
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _handleSendPressed(),
                  onChanged: (_) => setState(() {}), // Rebuild to update send button state
                  enabled: !_isSending,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                decoration: BoxDecoration(
                  color: _isSending 
                      ? AppColors.textSecondary 
                      : (_canSend ? AppColors.primary : AppColors.textSecondary.withOpacity(0.5)),
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  icon: _isSending
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.send, color: Colors.white),
                  onPressed: (_isSending || !_canSend) ? null : _handleSendPressed,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

