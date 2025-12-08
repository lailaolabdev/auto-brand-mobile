import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../../data/models/chat_event.dart';
import '../../data/services/chat_websocket_service.dart';
import '../../data/repositories/chat_repository.dart';
import '../../../conversations/data/models/conversation_model.dart';

// ============================================================
// CHAT STATE
// ============================================================

/// Combined state for real-time chat
class ChatRealtimeState {
  final bool isConnected;
  final bool isLoading;
  final int totalUnread;
  final Map<String, int> unreadByPlatform;
  final List<ConversationModel> conversations;
  final Map<String, List<MessageModel>>
      conversationMessages; // NEW: Messages per conversation
  final Map<String, bool> typingIndicators; // conversationId -> isTyping
  final Map<String, DateTime> readReceipts; // messageId -> readAt
  final String? currentConversationId; // Currently viewing conversation
  final String? error;

  const ChatRealtimeState({
    this.isConnected = false,
    this.isLoading = false,
    this.totalUnread = 0,
    this.unreadByPlatform = const {},
    this.conversations = const [],
    this.conversationMessages = const {},
    this.typingIndicators = const {},
    this.readReceipts = const {},
    this.currentConversationId,
    this.error,
  });

  ChatRealtimeState copyWith({
    bool? isConnected,
    bool? isLoading,
    int? totalUnread,
    Map<String, int>? unreadByPlatform,
    List<ConversationModel>? conversations,
    Map<String, List<MessageModel>>? conversationMessages,
    Map<String, bool>? typingIndicators,
    Map<String, DateTime>? readReceipts,
    String? currentConversationId,
    String? error,
  }) {
    return ChatRealtimeState(
      isConnected: isConnected ?? this.isConnected,
      isLoading: isLoading ?? this.isLoading,
      totalUnread: totalUnread ?? this.totalUnread,
      unreadByPlatform: unreadByPlatform ?? this.unreadByPlatform,
      conversations: conversations ?? this.conversations,
      conversationMessages: conversationMessages ?? this.conversationMessages,
      typingIndicators: typingIndicators ?? this.typingIndicators,
      readReceipts: readReceipts ?? this.readReceipts,
      currentConversationId:
          currentConversationId ?? this.currentConversationId,
      error: error,
    );
  }

  /// Get messages for a specific conversation
  List<MessageModel> getMessages(String conversationId) {
    return conversationMessages[conversationId] ?? [];
  }
}

// ============================================================
// CHAT REALTIME NOTIFIER
// ============================================================

/// StateNotifier that manages real-time chat state
class ChatRealtimeNotifier extends StateNotifier<ChatRealtimeState> {
  final ChatWebSocketService _wsService;
  final ChatRepository _repository;
  final Dio _dio = DioClient().dio;

  StreamSubscription<ChatEvent>? _eventSubscription;
  Timer? _typingDebounceTimer;

  ChatRealtimeNotifier(this._wsService, this._repository)
      : super(const ChatRealtimeState()) {
    _init();
  }

  /// Initialize the notifier
  Future<void> _init() async {
    print('ChatRealtimeNotifier: 🚀 Initializing...');

    // Subscribe to WebSocket events
    // The stream is always available because ChatWebSocketService creates it in constructor
    _eventSubscription = _wsService.events.listen(
      _handleEvent,
      onError: (error) {
        print('ChatRealtimeNotifier: ❌ Stream error - $error');
      },
      onDone: () {
        print('ChatRealtimeNotifier: ℹ️ Stream closed');
      },
    );

    print('ChatRealtimeNotifier: ✅ Subscribed to WebSocket event stream');

    // Load initial data
    await loadUnreadSummary();
  }

  /// Check if notifier is still active (not disposed)
  bool get _isActive => mounted;

  /// Handle incoming WebSocket event
  void _handleEvent(ChatEvent event) {
    if (!_isActive) {
      print(
          'ChatRealtimeNotifier: ⚠️ Ignoring event (disposed) - ${event.type}');
      return;
    }

    print('ChatRealtimeNotifier: ════════════════════════════════════════════');
    print('ChatRealtimeNotifier: 📨 RECEIVED EVENT: ${event.type}');
    print('ChatRealtimeNotifier:   Event class: ${event.runtimeType}');

    if (event is NewMessageEvent) {
      _handleNewMessage(event);
    } else if (event is AIResponseEvent) {
      _handleAIResponse(event);
    } else if (event is TypingEvent) {
      _handleTyping(event);
    } else if (event is MessageReadEvent) {
      _handleMessageRead(event);
    } else if (event is ConversationUpdatedEvent) {
      _handleConversationUpdated(event);
    } else if (event is UnreadCountUpdateEvent) {
      _handleUnreadCountUpdate(event);
    } else if (event is NewOrderEvent) {
      _handleNewOrder(event);
    } else if (event is ConnectedEvent) {
      if (_isActive) state = state.copyWith(isConnected: true, error: null);
    } else if (event is ErrorEvent) {
      if (_isActive) state = state.copyWith(error: event.message);
    }
  }

  /// Handle new message from customer
  void _handleNewMessage(NewMessageEvent event) {
    if (!_isActive) return;

    print('═══════════════════════════════════════════════════════════════');
    print('ChatRealtimeNotifier: 📩 HANDLING NEW MESSAGE');
    print('  ConversationId: ${event.conversationId}');
    print('  CustomerName: ${event.customerName}');
    print('  Message: "${event.message}"');
    print('  Platform: ${event.platform}');
    print('  Timestamp: ${event.timestamp}');
    print('  CurrentlyViewing: ${state.currentConversationId}');
    print('═══════════════════════════════════════════════════════════════');

    // Create the new message
    final newMessage = MessageModel(
      id: event.messageId ?? DateTime.now().millisecondsSinceEpoch.toString(),
      conversationId: event.conversationId,
      sender: 'customer',
      content: event.message,
      type: 'text',
      createdAt: event.timestamp,
    );

    // Update messages for this conversation
    final currentMessages =
        Map<String, List<MessageModel>>.from(state.conversationMessages);
    final existingCount = currentMessages[event.conversationId]?.length ?? 0;
    final messages =
        List<MessageModel>.from(currentMessages[event.conversationId] ?? []);
    messages.add(newMessage);
    currentMessages[event.conversationId] = messages;

    print(
        'ChatRealtimeNotifier: Messages updated - was $existingCount, now ${messages.length}');

    // Determine if we should increment unread (not viewing this conversation)
    final isViewingThisConvo =
        state.currentConversationId == event.conversationId;
    print('ChatRealtimeNotifier: Is viewing this convo? $isViewingThisConvo');

    state = state.copyWith(
      conversationMessages: currentMessages,
      totalUnread:
          isViewingThisConvo ? state.totalUnread : state.totalUnread + 1,
    );

    print(
        'ChatRealtimeNotifier: State updated - totalUnread: ${state.totalUnread}');

    // Update conversation list
    _updateOrCreateConversation(
        event.conversationId, event.message, event.timestamp,
        incrementUnread: !isViewingThisConvo);

    print('ChatRealtimeNotifier: ✅ New message fully processed');
  }

  /// Handle AI auto-response
  void _handleAIResponse(AIResponseEvent event) {
    if (!_isActive) return;

    print('ChatRealtimeNotifier: AI response in ${event.conversationId}');

    // Create the AI message
    final newMessage = MessageModel(
      id: event.messageId,
      conversationId: event.conversationId,
      sender: 'ai',
      content: event.content,
      type: 'text',
      createdAt: event.timestamp,
      aiModel: event.aiModel,
      aiLatencyMs: event.aiLatencyMs,
    );

    // Update messages for this conversation
    final currentMessages =
        Map<String, List<MessageModel>>.from(state.conversationMessages);
    final messages =
        List<MessageModel>.from(currentMessages[event.conversationId] ?? []);
    messages.add(newMessage);
    currentMessages[event.conversationId] = messages;

    state = state.copyWith(conversationMessages: currentMessages);

    // Update conversation last message
    _updateConversationInList(event.conversationId, (conv) {
      return conv.copyWith(
        lastMessageContent: event.content,
        lastMessageAt: event.timestamp,
      );
    });
  }

  /// Update or create a conversation in the list
  void _updateOrCreateConversation(
      String conversationId, String message, DateTime timestamp,
      {bool incrementUnread = true}) {
    final index = state.conversations.indexWhere((c) => c.id == conversationId);

    if (index != -1) {
      // Conversation exists - update it
      _updateConversationInList(conversationId, (conv) {
        return conv.copyWith(
          lastMessageContent: message,
          lastMessageAt: timestamp,
          unreadCount:
              incrementUnread ? conv.unreadCount + 1 : conv.unreadCount,
        );
      });
    } else {
      // Conversation not in list - reload conversations to include it
      print('ChatRealtimeNotifier: New conversation, reloading list...');
      loadConversations();
    }
  }

  /// Handle typing indicator
  void _handleTyping(TypingEvent event) {
    if (!_isActive) return;

    final newIndicators = Map<String, bool>.from(state.typingIndicators);

    if (event.isTyping) {
      newIndicators[event.conversationId] = true;
    } else {
      newIndicators.remove(event.conversationId);
    }

    state = state.copyWith(typingIndicators: newIndicators);
  }

  /// Handle message read receipt
  void _handleMessageRead(MessageReadEvent event) {
    if (!_isActive) return;

    final newReceipts = Map<String, DateTime>.from(state.readReceipts);

    for (final messageId in event.messageIds) {
      newReceipts[messageId] = event.timestamp;
    }

    state = state.copyWith(readReceipts: newReceipts);
  }

  /// Handle conversation state update
  void _handleConversationUpdated(ConversationUpdatedEvent event) {
    if (!_isActive) return;

    _updateConversationInList(event.conversationId, (conv) {
      return conv.copyWith(
        state: event.newState,
        unreadCount: event.unreadCount,
        aiEnabled: event.aiEnabled,
      );
    });
  }

  /// Handle unread count update from server
  void _handleUnreadCountUpdate(UnreadCountUpdateEvent event) {
    if (!_isActive) return;

    state = state.copyWith(
      totalUnread: event.totalUnread,
      unreadByPlatform: event.byPlatform,
    );
  }

  /// Handle new order event
  void _handleNewOrder(NewOrderEvent event) {
    // Could trigger a notification or update order state
    print('ChatRealtimeNotifier: New order ${event.orderNumber}');
  }

  /// Update a conversation in the list
  void _updateConversationInList(
    String conversationId,
    ConversationModel Function(ConversationModel) updater,
  ) {
    if (!_isActive) return;

    final index = state.conversations.indexWhere((c) => c.id == conversationId);
    if (index != -1) {
      final newList = List<ConversationModel>.from(state.conversations);
      newList[index] = updater(newList[index]);

      // Sort by last message time (most recent first)
      newList.sort((a, b) {
        if (a.lastMessageAt == null && b.lastMessageAt == null) return 0;
        if (a.lastMessageAt == null) return 1;
        if (b.lastMessageAt == null) return -1;
        return b.lastMessageAt!.compareTo(a.lastMessageAt!);
      });

      state = state.copyWith(conversations: newList);
    }
  }

  // ============================================================
  // PUBLIC METHODS
  // ============================================================

  /// Connect to WebSocket
  Future<void> connect() async {
    if (!_isActive) return;
    state = state.copyWith(isLoading: true);

    try {
      await _wsService.connect();
      if (_isActive) {
        state = state.copyWith(
          isConnected: _wsService.isConnected,
          isLoading: false,
          error: null,
        );
      }
    } catch (e) {
      if (_isActive) {
        state = state.copyWith(
          isLoading: false,
          error: 'Failed to connect: $e',
        );
      }
    }
  }

  /// Disconnect from WebSocket
  void disconnect() {
    _wsService.disconnect();
    if (_isActive) {
      state = state.copyWith(isConnected: false);
    }
  }

  /// Set current conversation (when user opens a chat)
  void setCurrentConversation(String? conversationId) {
    if (!_isActive) return;
    state = state.copyWith(currentConversationId: conversationId);

    if (conversationId != null) {
      // Subscribe to this conversation for real-time updates
      _wsService.subscribe([conversationId]);
    }
  }

  /// Load unread summary from REST API
  Future<void> loadUnreadSummary() async {
    if (!_isActive) return;

    try {
      final summary = await _repository.getUnreadSummary();
      if (!_isActive) return;

      final byPlatformRaw =
          summary['by_platform'] as Map<String, dynamic>? ?? {};
      final byPlatform = byPlatformRaw.map(
        (key, value) => MapEntry(key, (value as num?)?.toInt() ?? 0),
      );

      state = state.copyWith(
        totalUnread: summary['total_unread'] as int? ?? 0,
        unreadByPlatform: byPlatform,
      );
    } catch (e) {
      print('ChatRealtimeNotifier: Error loading unread summary - $e');
    }
  }

  /// Load conversations from REST API
  Future<void> loadConversations({String? status, String? platform}) async {
    if (!_isActive) return;
    state = state.copyWith(isLoading: true);

    try {
      final queryParams = <String, dynamic>{};
      if (status != null && status != 'all') {
        if (status == 'active') {
          queryParams['active'] = 'true';
        } else {
          queryParams['state'] = status;
        }
      }
      if (platform != null && platform != 'all') {
        queryParams['platform'] = platform;
      }

      final response = await _dio.get(
        '/brands/current/conversations',
        queryParameters: queryParams,
      );
      if (!_isActive) return;

      final data = response.data['data'] as List? ?? [];
      final conversations = data
          .map((e) => ConversationModel.fromJson(e as Map<String, dynamic>))
          .toList();

      state = state.copyWith(
        conversations: conversations,
        isLoading: false,
        error: null,
      );
    } on DioException catch (e) {
      if (!_isActive) return;
      if (e.response?.statusCode == 404) {
        state = state.copyWith(conversations: [], isLoading: false);
      } else {
        state = state.copyWith(
          isLoading: false,
          error: e.message,
        );
      }
    }
  }

  /// Load messages for a specific conversation
  Future<void> loadMessages(String conversationId) async {
    if (!_isActive) return;

    try {
      final response = await _dio.get('/conversations/$conversationId');
      if (!_isActive) return;

      // Parse messages from response
      final messagesData = response.data['messages'] as List? ?? [];
      final messages = messagesData
          .map((e) => MessageModel.fromJson(e as Map<String, dynamic>))
          .toList();

      // Update state with messages
      final currentMessages =
          Map<String, List<MessageModel>>.from(state.conversationMessages);
      currentMessages[conversationId] = messages;

      state = state.copyWith(conversationMessages: currentMessages);
    } on DioException catch (e) {
      print('ChatRealtimeNotifier: Error loading messages - $e');
    }
  }

  /// Add a new message (when user sends)
  void addMessage(String conversationId, MessageModel message) {
    if (!_isActive) return;

    final currentMessages =
        Map<String, List<MessageModel>>.from(state.conversationMessages);
    final messages =
        List<MessageModel>.from(currentMessages[conversationId] ?? []);
    messages.add(message);
    currentMessages[conversationId] = messages;

    state = state.copyWith(conversationMessages: currentMessages);
  }

  /// Mark conversation as read
  Future<void> markConversationAsRead(String conversationId) async {
    if (!_isActive) return;

    try {
      // Update local state immediately (optimistic update)
      _updateConversationInList(conversationId, (conv) {
        return conv.copyWith(unreadCount: 0);
      });

      // Also notify via WebSocket (for real-time sync)
      _wsService.markAsRead(conversationId);

      // And call REST API
      await _repository.markConversationAsRead(conversationId);

      // Reload unread summary
      if (_isActive) await loadUnreadSummary();
    } catch (e) {
      print('ChatRealtimeNotifier: Error marking as read - $e');
    }
  }

  /// Send typing indicator
  void sendTypingIndicator(String conversationId, bool isTyping) {
    _typingDebounceTimer?.cancel();

    if (isTyping) {
      _wsService.sendTypingStart(conversationId);
      _repository.sendTypingIndicator(conversationId, isTyping: true);

      // Auto-stop after 5 seconds
      _typingDebounceTimer = Timer(const Duration(seconds: 5), () {
        sendTypingIndicator(conversationId, false);
      });
    } else {
      _wsService.sendTypingStop(conversationId);
      _repository.sendTypingIndicator(conversationId, isTyping: false);
    }
  }

  /// Send read receipt to customer
  Future<void> sendReadReceipt(String conversationId) async {
    await _repository.sendReadReceipt(conversationId);
  }

  /// Check if a message has been read
  bool isMessageRead(String messageId) {
    return state.readReceipts.containsKey(messageId);
  }

  /// Check if customer is typing in a conversation
  bool isCustomerTyping(String conversationId) {
    return state.typingIndicators[conversationId] ?? false;
  }

  @override
  void dispose() {
    _eventSubscription?.cancel();
    _typingDebounceTimer?.cancel();
    super.dispose();
  }
}

// ============================================================
// PROVIDERS
// ============================================================

/// Main provider for real-time chat functionality
final chatRealtimeProvider =
    StateNotifierProvider<ChatRealtimeNotifier, ChatRealtimeState>((ref) {
  final wsService = ref.watch(chatWebSocketServiceProvider);
  final repository = ref.watch(chatRepositoryProvider);
  return ChatRealtimeNotifier(wsService, repository);
});

/// Convenience provider for total unread count (for badge)
final totalUnreadProvider = Provider<int>((ref) {
  return ref.watch(chatRealtimeProvider).totalUnread;
});

/// Convenience provider for checking if customer is typing
final isTypingProvider = Provider.family<bool, String>((ref, conversationId) {
  return ref.watch(chatRealtimeProvider).typingIndicators[conversationId] ??
      false;
});

/// Convenience provider for WebSocket connection state
final isChatConnectedProvider = Provider<bool>((ref) {
  return ref.watch(chatRealtimeProvider).isConnected;
});

/// Provider for messages of a specific conversation
final conversationMessagesProvider =
    Provider.family<List<MessageModel>, String>((ref, conversationId) {
  return ref.watch(chatRealtimeProvider).getMessages(conversationId);
});
