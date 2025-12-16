// ============================================================
// CHAT REALTIME PROVIDER - SINGLE SOURCE OF TRUTH
// ============================================================
//
// This is the SINGLE SOURCE OF TRUTH for all chat-related state.
// All chat UI components should use providers defined here.
//
// ARCHITECTURE:
// ┌─────────────────────────────────────────┐
// │         WebSocket Events               │
// └────────────────┬────────────────────────┘
//                  │
//                  ▼
// ┌─────────────────────────────────────────┐
// │       ChatRealtimeNotifier             │
// │    (Single State Manager with          │
// │     Deduplication & Batched Updates)   │
// └────────────────┬────────────────────────┘
//                  │
//     ┌────────────┼────────────┐
//     ▼            ▼            ▼
// ┌────────┐ ┌──────────┐ ┌─────────────┐
// │totalUn-│ │conversa- │ │typingIndica-│
// │readPro-│ │tionsLis- │ │torsProvider │
// │vider   │ │tProvider │ │             │
// └────────┘ └──────────┘ └─────────────┘
//     │            │            │
//     ▼            ▼            ▼
// ┌─────────────────────────────────────────┐
// │              UI Widgets                 │
// │   (Badge, Lists, Chat Detail, etc.)    │
// └─────────────────────────────────────────┘
//
// IMPORTANT:
// - DO NOT create separate state for unread counts elsewhere
// - DO NOT subscribe to WebSocket events directly in widgets
// - Use the focused providers (totalUnreadProvider, etc.) for efficiency
// ============================================================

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
  final Map<String, List<MessageModel>> conversationMessages;
  final Map<String, bool> typingIndicators;
  final Map<String, DateTime> readReceipts;
  final String? currentConversationId;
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

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ChatRealtimeState &&
        other.isConnected == isConnected &&
        other.isLoading == isLoading &&
        other.totalUnread == totalUnread &&
        other.currentConversationId == currentConversationId &&
        other.error == error;
    // Note: We intentionally don't deep compare collections for performance
    // The state is considered changed if the reference changes
  }

  @override
  int get hashCode => Object.hash(
        isConnected,
        isLoading,
        totalUnread,
        currentConversationId,
        error,
      );
}

// ============================================================
// CHAT REALTIME NOTIFIER
// ============================================================

/// StateNotifier that manages real-time chat state
///
/// SINGLE SOURCE OF TRUTH for all chat-related state:
/// - Unread counts
/// - Conversations list
/// - Messages per conversation
/// - Typing indicators
/// - Read receipts
/// - Connection status
class ChatRealtimeNotifier extends StateNotifier<ChatRealtimeState> {
  final ChatWebSocketService _wsService;
  final ChatRepository _repository;
  final Dio _dio = DioClient().dio;

  StreamSubscription<ChatEvent>? _eventSubscription;
  Timer? _typingDebounceTimer;

  /// Message deduplication: tracks processed message IDs to prevent double counting
  final Set<String> _processedMessageIds = {};

  /// Maximum size of deduplication cache (prevents memory leak)
  static const int _maxDeduplicationCacheSize = 1000;

  ChatRealtimeNotifier(this._wsService, this._repository)
      : super(const ChatRealtimeState()) {
    _init();
  }

  /// Initialize the notifier
  Future<void> _init() async {
    print('ChatRealtimeNotifier: 🚀 Initializing...');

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

    print('ChatRealtimeNotifier: 📨 RECEIVED: ${event.type}');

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
      _handleConnectedEvent(event);
    } else if (event is ErrorEvent) {
      if (_isActive) state = state.copyWith(error: event.message);
    }
  }

  /// Handle new message from customer - BATCHED STATE UPDATE with DEDUPLICATION
  void _handleNewMessage(NewMessageEvent event) {
    if (!_isActive) return;

    // Generate stable message ID for deduplication
    final messageId = event.messageId ??
        '${event.conversationId}_${event.timestamp.millisecondsSinceEpoch}';

    // ═══════════════════════════════════════════════════════════════════════
    // DEDUPLICATION CHECK: Prevent double-counting
    // This handles cases where:
    // 1. Backend sends duplicate events (new_message + new_comment for same msg)
    // 2. Reconnection replays recent messages
    // 3. Race conditions between WebSocket events
    // ═══════════════════════════════════════════════════════════════════════
    if (_processedMessageIds.contains(messageId)) {
      print('ChatRealtimeNotifier: ⚠️ DUPLICATE message ignored: $messageId');
      return;
    }

    // Add to processed set
    _processedMessageIds.add(messageId);

    // Cleanup old entries if cache is too large (prevent memory leak)
    if (_processedMessageIds.length > _maxDeduplicationCacheSize) {
      final toRemove = _processedMessageIds.take(100).toList();
      _processedMessageIds.removeAll(toRemove);
      print(
          'ChatRealtimeNotifier: 🧹 Cleaned up ${toRemove.length} old message IDs');
    }

    print(
        'ChatRealtimeNotifier: 📩 New message: "$messageId" - "${event.message}"');

    // Create the new message
    final newMessage = MessageModel(
      id: messageId,
      conversationId: event.conversationId,
      sender: 'customer',
      content: event.message,
      type: 'text',
      createdAt: event.timestamp,
    );

    // Prepare updated messages map
    final updatedMessages =
        Map<String, List<MessageModel>>.from(state.conversationMessages);
    final messages =
        List<MessageModel>.from(updatedMessages[event.conversationId] ?? []);
    messages.add(newMessage);
    updatedMessages[event.conversationId] = messages;

    // Determine if viewing this conversation
    final isViewingThisConvo =
        state.currentConversationId == event.conversationId;

    // DEBUG: Log current state
    print(
        'ChatRealtimeNotifier: 🔍 Current conversation ID: ${state.currentConversationId}');
    print(
        'ChatRealtimeNotifier: 🔍 New message conversation ID: ${event.conversationId}');
    print(
        'ChatRealtimeNotifier: 🔍 Is viewing this convo: $isViewingThisConvo');
    print(
        'ChatRealtimeNotifier: 🔍 Current total unread: ${state.totalUnread}');

    // Use backend's authoritative unread count if provided (Hybrid approach),
    // otherwise calculate locally for backward compatibility
    final newUnreadCount = event.conversationUnreadCount != null
        ? _calculateTotalUnreadWithBackendCount(
            event.conversationId,
            event.conversationUnreadCount!,
          )
        : (isViewingThisConvo ? state.totalUnread : state.totalUnread + 1);

    if (event.conversationUnreadCount != null) {
      print(
          'ChatRealtimeNotifier: ✅ Using backend count: ${event.conversationUnreadCount} for conversation');
    }
    print('ChatRealtimeNotifier: 🔍 New total unread will be: $newUnreadCount');

    // Prepare updated conversations list with backend counts
    final updatedConversations = _getUpdatedConversationsList(
      event.conversationId,
      event.message,
      event.timestamp,
      backendUnreadCount: event.conversationUnreadCount, // Pass backend count
      incrementUnread: !isViewingThisConvo,
    );

    // SINGLE BATCHED STATE UPDATE - prevents multiple rebuilds
    state = state.copyWith(
      conversationMessages: updatedMessages,
      totalUnread: newUnreadCount,
      conversations: updatedConversations,
    );

    print(
        'ChatRealtimeNotifier: ✅ Message processed (unread: $newUnreadCount, cache: ${_processedMessageIds.length})');
  }

  /// Get updated conversations list without modifying state
  List<ConversationModel> _getUpdatedConversationsList(
    String conversationId,
    String message,
    DateTime timestamp, {
    int? backendUnreadCount, // Backend's authoritative count (Hybrid approach)
    bool incrementUnread = true,
  }) {
    final index = state.conversations.indexWhere((c) => c.id == conversationId);
    if (index == -1)
      return state.conversations; // Will trigger reload separately

    final newList = List<ConversationModel>.from(state.conversations);
    final conv = newList[index];

    // Use backend count if provided, otherwise calculate locally
    final newUnreadCount = backendUnreadCount ??
        (incrementUnread ? conv.unreadCount + 1 : conv.unreadCount);

    newList[index] = conv.copyWith(
      lastMessageContent: message,
      lastMessageAt: timestamp,
      unreadCount: newUnreadCount, // Use calculated count (backend or local)
    );

    // Sort by last message time
    newList.sort((a, b) {
      if (a.lastMessageAt == null && b.lastMessageAt == null) return 0;
      if (a.lastMessageAt == null) return 1;
      if (b.lastMessageAt == null) return -1;
      return b.lastMessageAt!.compareTo(a.lastMessageAt!);
    });

    return newList;
  }

  /// Calculate total unread count using backend's authoritative count for one conversation
  /// This ensures the total unread badge is always accurate (Hybrid approach)
  int _calculateTotalUnreadWithBackendCount(
    String conversationId,
    int backendCount,
  ) {
    // Sum all conversation unread counts, using backend count for this conversation
    int total = 0;
    for (final conv in state.conversations) {
      if (conv.id == conversationId) {
        total += backendCount; // Use backend's authoritative count
      } else {
        total += conv.unreadCount; // Use existing count for other conversations
      }
    }
    print(
        'ChatRealtimeNotifier: 📊 Calculated total unread: $total (backend count: $backendCount for $conversationId)');
    return total;
  }

  /// Handle AI auto-response - BATCHED STATE UPDATE
  void _handleAIResponse(AIResponseEvent event) {
    if (!_isActive) return;

    print('ChatRealtimeNotifier: 🤖 AI response in ${event.conversationId}');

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

    // Prepare updated messages
    final updatedMessages =
        Map<String, List<MessageModel>>.from(state.conversationMessages);
    final messages =
        List<MessageModel>.from(updatedMessages[event.conversationId] ?? []);
    messages.add(newMessage);
    updatedMessages[event.conversationId] = messages;

    // Prepare updated conversations
    final updatedConversations = _getUpdatedConversationsList(
      event.conversationId,
      event.content,
      event.timestamp,
      incrementUnread: false,
    );

    // SINGLE BATCHED STATE UPDATE
    state = state.copyWith(
      conversationMessages: updatedMessages,
      conversations: updatedConversations,
    );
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

    final index =
        state.conversations.indexWhere((c) => c.id == event.conversationId);
    if (index == -1) return;

    final newList = List<ConversationModel>.from(state.conversations);
    newList[index] = newList[index].copyWith(
      state: event.newState,
      unreadCount: event.unreadCount,
      aiEnabled: event.aiEnabled,
    );

    state = state.copyWith(conversations: newList);
  }

  /// Handle unread count update from server
  ///
  /// This SETS the authoritative count from the server.
  /// It acts as a "correction" mechanism - if our local count drifted,
  /// the server's count is the source of truth.
  void _handleUnreadCountUpdate(UnreadCountUpdateEvent event) {
    if (!_isActive) return;

    final previousCount = state.totalUnread;
    final serverCount = event.totalUnread;

    // Only log if there's a difference (potential drift detection)
    if (previousCount != serverCount) {
      print(
          'ChatRealtimeNotifier: 📊 Unread count sync: local=$previousCount → server=$serverCount');
    }

    state = state.copyWith(
      totalUnread: serverCount,
      unreadByPlatform: event.byPlatform,
    );
  }

  /// Handle new order event
  void _handleNewOrder(NewOrderEvent event) {
    print('ChatRealtimeNotifier: 📦 New order ${event.orderNumber}');
  }

  /// Handle connected event with sync hints (NEW!)
  /// This is triggered when WebSocket reconnects and server indicates missed messages
  void _handleConnectedEvent(ConnectedEvent event) {
    if (!_isActive) return;

    print(
        'ChatRealtimeNotifier: ✅ Connected - syncRequired: ${event.syncRequired}');

    // Update connection state
    state = state.copyWith(isConnected: true, error: null);

    // Handle sync if required (missed messages while offline)
    if (event.syncRequired && event.conversationsToSync.isNotEmpty) {
      print(
          'ChatRealtimeNotifier: 📥 Syncing ${event.conversationsToSync.length} conversations...');
      syncConversations(event.conversationsToSync);
    }

    // Always reload unread summary on reconnect to ensure counts are accurate
    loadUnreadSummary();
  }

  /// Sync specific conversations (fetch latest messages from REST API)
  /// This is called after reconnect when server indicates missed messages
  /// Uses deduplication to prevent duplicate messages
  Future<void> syncConversations(List<String> conversationIds) async {
    if (!_isActive) return;

    print(
        'ChatRealtimeNotifier: 🔄 Starting sync for ${conversationIds.length} conversations');

    for (final convId in conversationIds) {
      try {
        // Fetch latest messages from REST API
        final response = await _dio.get(
          '/conversations/$convId/messages',
          queryParameters: {'limit': 20},
        );
        if (!_isActive) return;

        final messagesData = response.data['data'] as List? ?? [];
        if (messagesData.isEmpty) continue;

        final messages = messagesData
            .map((e) => MessageModel.fromJson(e as Map<String, dynamic>))
            .toList();

        // Deduplicate by checking message IDs
        int newCount = 0;
        for (final message in messages) {
          final messageId = message.id;

          // Skip if already processed (deduplication)
          if (_processedMessageIds.contains(messageId)) {
            continue;
          }

          // Mark as processed
          _processedMessageIds.add(messageId);
          newCount++;

          // Add to conversation messages
          final currentMessages =
              Map<String, List<MessageModel>>.from(state.conversationMessages);
          final convMessages =
              List<MessageModel>.from(currentMessages[convId] ?? []);

          // Only add if not already in list (extra safety)
          if (!convMessages.any((m) => m.id == messageId)) {
            convMessages.add(message);
            // Sort by time
            convMessages.sort((a, b) => a.createdAt.compareTo(b.createdAt));
            currentMessages[convId] = convMessages;
            state = state.copyWith(conversationMessages: currentMessages);
          }
        }

        print(
            'ChatRealtimeNotifier: ✅ Synced $convId - $newCount new messages');
      } on DioException catch (e) {
        print('ChatRealtimeNotifier: ⚠️ Failed to sync $convId: ${e.message}');
      }
    }

    // Reload conversation list to get updated metadata
    await loadConversations();

    print('ChatRealtimeNotifier: ✅ Sync complete');
  }

  // ============================================================
  // PUBLIC METHODS
  // ============================================================

  /// Connect to WebSocket
  /// Safe to call multiple times - has internal guard to prevent duplicate connections
  Future<void> connect() async {
    if (!_isActive) return;

    // Guard: Skip if already connected or connecting
    if (state.isConnected || state.isLoading) {
      print(
          'ChatRealtimeNotifier: Skipping connect (already connected or loading)');
      return;
    }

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

    print('ChatRealtimeNotifier: 🎯 setCurrentConversation called');
    print('  Old ID: ${state.currentConversationId}');
    print('  New ID: $conversationId');

    state = state.copyWith(currentConversationId: conversationId);

    print('  State updated. Current ID now: ${state.currentConversationId}');

    if (conversationId != null) {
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

    print('ChatRealtimeNotifier: 📋 Loading conversations...');
    print(
        'ChatRealtimeNotifier:   Filter - status: $status, platform: $platform');

    // DEBUG: Log the current brand first
    try {
      final brandResponse = await _dio.get('/brands/current');
      final brandData = brandResponse.data['data'] ?? brandResponse.data;
      print(
          'ChatRealtimeNotifier: 🏢 Current Brand: "${brandData['name']}" (ID: ${brandData['id']})');
    } catch (e) {
      print('ChatRealtimeNotifier: ⚠️ Could not fetch current brand: $e');
    }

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

      print('ChatRealtimeNotifier:   Query params: $queryParams');

      final response = await _dio.get(
        '/brands/current/conversations',
        queryParameters: queryParams,
      );
      if (!_isActive) return;

      // DEBUG: Log full response
      print('ChatRealtimeNotifier: ✅ API Response received');
      print('ChatRealtimeNotifier:   Status Code: ${response.statusCode}');
      print(
          'ChatRealtimeNotifier:   Response Type: ${response.data.runtimeType}');
      print(
          'ChatRealtimeNotifier:   Response Keys: ${response.data is Map ? (response.data as Map).keys.toList() : 'N/A'}');

      // Handle different response formats
      List<dynamic> data;
      if (response.data is List) {
        // Direct array response
        print('ChatRealtimeNotifier:   Format: Direct array');
        data = response.data as List;
      } else if (response.data is Map && response.data['data'] != null) {
        // Wrapped in {"data": [...]}
        print('ChatRealtimeNotifier:   Format: Wrapped in "data" key');
        data = response.data['data'] as List? ?? [];
      } else if (response.data is Map &&
          response.data['conversations'] != null) {
        // Alternative: {"conversations": [...]}
        print('ChatRealtimeNotifier:   Format: Wrapped in "conversations" key');
        data = response.data['conversations'] as List? ?? [];
      } else {
        print('ChatRealtimeNotifier: ⚠️ Unknown response format!');
        print('ChatRealtimeNotifier:   Full response: ${response.data}');
        data = [];
      }

      print('ChatRealtimeNotifier:   Conversations count: ${data.length}');

      final conversations = data
          .map((e) => ConversationModel.fromJson(e as Map<String, dynamic>))
          .toList();

      print(
          'ChatRealtimeNotifier: ✅ Parsed ${conversations.length} conversations');
      if (conversations.isNotEmpty) {
        print(
            'ChatRealtimeNotifier:   First conversation: ${conversations.first.customerName} (unread: ${conversations.first.unreadCount})');
      }

      state = state.copyWith(
        conversations: conversations,
        isLoading: false,
        error: null,
      );
    } on DioException catch (e) {
      if (!_isActive) return;
      print('ChatRealtimeNotifier: ❌ DioException loading conversations');
      print('ChatRealtimeNotifier:   Status Code: ${e.response?.statusCode}');
      print('ChatRealtimeNotifier:   Message: ${e.message}');
      print('ChatRealtimeNotifier:   Response: ${e.response?.data}');

      if (e.response?.statusCode == 404) {
        print(
            'ChatRealtimeNotifier:   ⚠️ 404 - Setting conversations to empty');
        state = state.copyWith(conversations: [], isLoading: false);
      } else {
        state = state.copyWith(
          isLoading: false,
          error: e.message,
        );
      }
    } catch (e, stack) {
      print('ChatRealtimeNotifier: ❌ Unexpected error loading conversations');
      print('ChatRealtimeNotifier:   Error: $e');
      print('ChatRealtimeNotifier:   Stack: $stack');
      if (_isActive) {
        state = state.copyWith(
          isLoading: false,
          error: e.toString(),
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

      final messagesData = response.data['messages'] as List? ?? [];
      final messages = messagesData
          .map((e) => MessageModel.fromJson(e as Map<String, dynamic>))
          .toList();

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
      final index =
          state.conversations.indexWhere((c) => c.id == conversationId);
      if (index != -1) {
        final newList = List<ConversationModel>.from(state.conversations);
        newList[index] = newList[index].copyWith(unreadCount: 0);
        state = state.copyWith(conversations: newList);
      }

      _wsService.markAsRead(conversationId);
      await _repository.markConversationAsRead(conversationId);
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

// ============================================================
// FOCUSED DERIVED PROVIDERS - Use these in widgets!
// ============================================================

/// Provider for total unread count (for badge) - ONLY rebuilds when unread changes
final totalUnreadProvider = Provider<int>((ref) {
  return ref.watch(chatRealtimeProvider.select((s) => s.totalUnread));
});

/// Provider for connection status - ONLY rebuilds when connection changes
final isChatConnectedProvider = Provider<bool>((ref) {
  return ref.watch(chatRealtimeProvider.select((s) => s.isConnected));
});

/// Provider for loading state - ONLY rebuilds when loading changes
final isChatLoadingProvider = Provider<bool>((ref) {
  return ref.watch(chatRealtimeProvider.select((s) => s.isLoading));
});

/// Provider for conversations list - ONLY rebuilds when conversations change
final conversationsListProvider = Provider<List<ConversationModel>>((ref) {
  return ref.watch(chatRealtimeProvider.select((s) => s.conversations));
});

/// Provider for typing indicators - ONLY rebuilds when typing changes
final typingIndicatorsProvider = Provider<Map<String, bool>>((ref) {
  return ref.watch(chatRealtimeProvider.select((s) => s.typingIndicators));
});

/// Provider for checking if a specific customer is typing
final isTypingProvider = Provider.family<bool, String>((ref, conversationId) {
  return ref.watch(chatRealtimeProvider
      .select((s) => s.typingIndicators[conversationId] ?? false));
});

/// Provider for messages of a specific conversation - ONLY rebuilds when THAT conversation's messages change
final conversationMessagesProvider =
    Provider.family<List<MessageModel>, String>((ref, conversationId) {
  return ref
      .watch(chatRealtimeProvider.select((s) => s.getMessages(conversationId)));
});

/// Provider for current conversation ID
final currentConversationProvider = Provider<String?>((ref) {
  return ref.watch(chatRealtimeProvider.select((s) => s.currentConversationId));
});
