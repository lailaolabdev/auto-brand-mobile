import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/storage/secure_storage.dart';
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
  final Map<String, bool> typingIndicators; // conversationId -> isTyping
  final Map<String, DateTime> readReceipts; // messageId -> readAt
  final String? error;

  const ChatRealtimeState({
    this.isConnected = false,
    this.isLoading = false,
    this.totalUnread = 0,
    this.unreadByPlatform = const {},
    this.conversations = const [],
    this.typingIndicators = const {},
    this.readReceipts = const {},
    this.error,
  });

  ChatRealtimeState copyWith({
    bool? isConnected,
    bool? isLoading,
    int? totalUnread,
    Map<String, int>? unreadByPlatform,
    List<ConversationModel>? conversations,
    Map<String, bool>? typingIndicators,
    Map<String, DateTime>? readReceipts,
    String? error,
  }) {
    return ChatRealtimeState(
      isConnected: isConnected ?? this.isConnected,
      isLoading: isLoading ?? this.isLoading,
      totalUnread: totalUnread ?? this.totalUnread,
      unreadByPlatform: unreadByPlatform ?? this.unreadByPlatform,
      conversations: conversations ?? this.conversations,
      typingIndicators: typingIndicators ?? this.typingIndicators,
      readReceipts: readReceipts ?? this.readReceipts,
      error: error,
    );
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
    // Subscribe to WebSocket events
    _eventSubscription = _wsService.events.listen(_handleEvent);

    // Load initial data
    await loadUnreadSummary();
  }

  /// Handle incoming WebSocket event
  void _handleEvent(ChatEvent event) {
    print('ChatRealtimeNotifier: Received event - ${event.type}');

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
      state = state.copyWith(isConnected: true, error: null);
    } else if (event is ErrorEvent) {
      state = state.copyWith(error: event.message);
    }
  }

  /// Handle new message from customer
  void _handleNewMessage(NewMessageEvent event) {
    // Increment unread count
    state = state.copyWith(
      totalUnread: state.totalUnread + 1,
    );

    // Update conversation in list if exists
    _updateConversationInList(event.conversationId, (conv) {
      return conv.copyWith(
        lastMessageContent: event.message,
        lastMessageAt: event.timestamp,
        unreadCount: conv.unreadCount + 1,
      );
    });
  }

  /// Handle AI auto-response
  void _handleAIResponse(AIResponseEvent event) {
    // AI responses don't increase unread count
    // Just update the conversation
    _updateConversationInList(event.conversationId, (conv) {
      return conv.copyWith(
        lastMessageContent: event.content,
        lastMessageAt: event.timestamp,
      );
    });
  }

  /// Handle typing indicator
  void _handleTyping(TypingEvent event) {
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
    final newReceipts = Map<String, DateTime>.from(state.readReceipts);

    for (final messageId in event.messageIds) {
      newReceipts[messageId] = event.timestamp;
    }

    state = state.copyWith(readReceipts: newReceipts);
  }

  /// Handle conversation state update
  void _handleConversationUpdated(ConversationUpdatedEvent event) {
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
    state = state.copyWith(isLoading: true);

    try {
      final storage = SecureStorage();
      final token = await storage.getAccessToken();

      if (token != null) {
        await _wsService.connect(token);
        state = state.copyWith(
          isConnected: _wsService.isConnected,
          isLoading: false,
          error: null,
        );
      } else {
        state = state.copyWith(
          isLoading: false,
          error: 'No access token available',
        );
      }
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to connect: $e',
      );
    }
  }

  /// Disconnect from WebSocket
  void disconnect() {
    _wsService.disconnect();
    state = state.copyWith(isConnected: false);
  }

  /// Load unread summary from REST API
  Future<void> loadUnreadSummary() async {
    try {
      final summary = await _repository.getUnreadSummary();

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

  /// Mark conversation as read
  Future<void> markConversationAsRead(String conversationId) async {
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
      await loadUnreadSummary();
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
