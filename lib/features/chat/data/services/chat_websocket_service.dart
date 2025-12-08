import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/storage/secure_storage.dart';
import '../models/chat_event.dart';

/// Configuration for WebSocket connection
class WebSocketConfig {
  static const String wsBaseUrl =
      'ws://localhost:8080'; // Change for production
  static const Duration pingInterval = Duration(seconds: 30);
  static const Duration reconnectDelay = Duration(seconds: 2);
  static const int maxReconnectAttempts = 5;
}

/// Connection state for the WebSocket
enum WebSocketConnectionState {
  disconnected,
  connecting,
  connected,
  reconnecting,
  error,
}

/// WebSocket service for real-time chat updates
///
/// This service manages WebSocket connections and provides a stream of chat events.
/// The event stream is created immediately in the constructor (not lazily) to ensure
/// listeners can subscribe before the connection is established.
class ChatWebSocketService {
  WebSocketChannel? _channel;
  Timer? _pingTimer;
  Timer? _reconnectTimer;
  final SecureStorage _storage = SecureStorage();

  /// Event stream controller - created immediately in constructor
  /// This is a broadcast stream to allow multiple listeners (industry standard pattern)
  final StreamController<ChatEvent> _eventController =
      StreamController<ChatEvent>.broadcast();

  WebSocketConnectionState _connectionState =
      WebSocketConnectionState.disconnected;
  int _reconnectAttempts = 0;
  DateTime? _lastPingAt;
  bool _isRefreshingToken = false;
  bool _isDisposed = false;

  /// Stream of chat events - always available, never null
  Stream<ChatEvent> get events => _eventController.stream;

  /// Current connection state
  WebSocketConnectionState get connectionState => _connectionState;

  /// Whether currently connected
  bool get isConnected =>
      _connectionState == WebSocketConnectionState.connected;

  /// Constructor - logs initialization for debugging
  ChatWebSocketService() {
    print(
        'WebSocket: 🚀 Service initialized - event stream ready for listeners');
  }

  /// Connect to WebSocket server using FRESH token from storage
  Future<void> connect([String? providedToken]) async {
    if (_isDisposed) {
      print('WebSocket: ⚠️ Service is disposed, cannot connect');
      return;
    }

    if (_connectionState == WebSocketConnectionState.connecting ||
        _connectionState == WebSocketConnectionState.connected) {
      print('WebSocket: Already connected or connecting');
      return;
    }

    _connectionState = WebSocketConnectionState.connecting;
    print('WebSocket: 🔄 Connecting...');

    // ALWAYS get fresh token from storage (not cached)
    final accessToken = providedToken ?? await _storage.getAccessToken();

    if (accessToken == null) {
      print('WebSocket: No access token available');
      _connectionState = WebSocketConnectionState.error;
      return;
    }

    // Debug: Log token info (first 50 chars only for security)
    final tokenPreview = accessToken.length > 50
        ? '${accessToken.substring(0, 50)}...'
        : accessToken;
    print('WebSocket: Token preview: $tokenPreview');

    // Step 1: Validate token with REST API first (this may auto-refresh via Dio interceptor)
    print('WebSocket: Validating token with REST API...');
    final isTokenValid = await _validateToken();
    if (!isTokenValid) {
      print('WebSocket: ❌ Token validation failed, aborting connection');
      _connectionState = WebSocketConnectionState.error;
      return;
    }
    print('WebSocket: ✅ Token is valid');

    // Get fresh token AGAIN after validation (in case Dio interceptor refreshed it)
    final freshToken = await _storage.getAccessToken();
    if (freshToken == null) {
      print('WebSocket: Token was cleared during validation');
      _connectionState = WebSocketConnectionState.error;
      return;
    }

    try {
      final uri =
          Uri.parse('${WebSocketConfig.wsBaseUrl}/ws?token=$freshToken');
      print('WebSocket: Connecting to ${WebSocketConfig.wsBaseUrl}/ws');

      _channel = WebSocketChannel.connect(uri);

      // Listen to the stream
      _channel!.stream.listen(
        _handleMessage,
        onError: _handleError,
        onDone: _handleDisconnect,
        cancelOnError: false,
      );

      _connectionState = WebSocketConnectionState.connected;
      _reconnectAttempts = 0;

      // Start ping timer
      _startPingTimer();

      print('WebSocket: ✅ Connected successfully');
    } catch (e) {
      print('WebSocket: Connection error - $e');
      _connectionState = WebSocketConnectionState.error;
      _handleError(e);
    }
  }

  /// Validate access token by calling REST API
  /// This uses DioClient which has auto-refresh interceptors
  Future<bool> _validateToken() async {
    try {
      final dio = DioClient().dio;
      // Use /brands/current - this will auto-refresh token if expired via Dio interceptor
      final response = await dio.get('/brands/current');

      if (response.statusCode == 200) {
        final brandName = response.data['name'] ?? 'unknown';
        print('WebSocket: Token valid, current brand: $brandName');
        return true;
      }
      return false;
    } on DioException catch (e) {
      print(
          'WebSocket: Token validation error - ${e.response?.statusCode}: ${e.message}');
      if (e.response?.statusCode == 401) {
        print('WebSocket: ❌ Token is expired or invalid (401 Unauthorized)');
        // Try to refresh token manually
        return await _refreshToken();
      } else if (e.response?.statusCode == 404) {
        // 404 means no brands yet, but token is still valid (new user)
        print('WebSocket: Token valid but no brands yet (new user)');
        return true;
      }
      return false;
    } catch (e) {
      print('WebSocket: Token validation exception - $e');
      return false;
    }
  }

  /// Manually refresh the access token
  Future<bool> _refreshToken() async {
    if (_isRefreshingToken) {
      print('WebSocket: Token refresh already in progress');
      return false;
    }

    _isRefreshingToken = true;
    print('WebSocket: Attempting to refresh token...');

    try {
      final refreshToken = await _storage.getRefreshToken();
      if (refreshToken == null) {
        print('WebSocket: No refresh token available');
        return false;
      }

      final dio = DioClient().dio;
      final response = await dio.post('/auth/refresh-token', data: {
        'refresh_token': refreshToken,
      });

      if (response.statusCode == 200) {
        final newAccessToken = response.data['access_token'];
        final newRefreshToken = response.data['refresh_token'];

        // Save new tokens
        await _storage.saveAccessToken(newAccessToken);
        if (newRefreshToken != null) {
          await _storage.saveRefreshToken(newRefreshToken);
        }

        print('WebSocket: ✅ Token refreshed successfully');
        return true;
      }
      return false;
    } on DioException catch (e) {
      print('WebSocket: Token refresh failed - ${e.response?.statusCode}');
      return false;
    } catch (e) {
      print('WebSocket: Token refresh exception - $e');
      return false;
    } finally {
      _isRefreshingToken = false;
    }
  }

  /// Handle incoming message
  void _handleMessage(dynamic data) {
    if (_isDisposed) return;

    try {
      final jsonData = jsonDecode(data as String) as Map<String, dynamic>;
      final eventType = jsonData['type'] as String?;
      print('WebSocket: ═══════════════════════════════════════════');
      print('WebSocket: Received - $eventType');

      // Enhanced logging for new message events
      if (eventType == 'new_comment' ||
          eventType == 'new_message' ||
          eventType == 'new_dm' ||
          eventType == 'customer_message') {
        print('WebSocket: 📩 NEW MESSAGE EVENT DETAILS:');
        print('WebSocket:   Type: $eventType');
        final eventData = jsonData['data'] as Map<String, dynamic>?;
        if (eventData != null) {
          print('WebSocket:   ConversationId: ${eventData['conversation_id']}');
          print('WebSocket:   CustomerName: ${eventData['customer_name']}');
          print('WebSocket:   Message: "${eventData['message']}"');
          print('WebSocket:   Platform: ${eventData['platform']}');
          print('WebSocket:   MessageId: ${eventData['message_id']}');
        }
        print('WebSocket:   Full Data: $jsonData');
      }

      // Handle error events specially
      if (eventType == 'error') {
        _handleErrorEvent(jsonData);
        return;
      }

      final event = ChatEvent.fromJson(jsonData);

      // Emit to stream - this will notify all listeners (ChatRealtimeNotifier)
      if (!_eventController.isClosed) {
        _eventController.add(event);
        print('WebSocket: ✅ Event emitted to stream: ${event.runtimeType}');
        print(
            'WebSocket: 📢 Stream has listeners: ${_eventController.hasListener}');
      } else {
        print('WebSocket: ⚠️ Cannot emit - stream controller is closed');
      }

      // Handle pong for keep-alive logging
      if (event is PongEvent) {
        print('WebSocket: Received pong at ${DateTime.now()}');
      }
    } catch (e, stackTrace) {
      print('WebSocket: ❌ Error parsing message - $e');
      print('WebSocket: StackTrace: $stackTrace');
      print('WebSocket: Raw message: $data');
    }
  }

  /// Handle error event from WebSocket
  void _handleErrorEvent(Map<String, dynamic> jsonData) {
    final errorCode = jsonData['code'] ?? 'unknown';
    final errorMessage = jsonData['message'] ?? 'No message';
    print('WebSocket: ❌ Error event received!');
    print('WebSocket: Error code: $errorCode');
    print('WebSocket: Error message: $errorMessage');
    print('WebSocket: Full error data: $jsonData');

    // Handle TOKEN_EXPIRED specifically
    if (errorCode == 'TOKEN_EXPIRED' || errorCode == 'INVALID_TOKEN') {
      print('WebSocket: Token expired - will refresh and reconnect');
      _handleTokenExpired();
      return;
    }

    // For other errors, emit to stream
    if (!_eventController.isClosed) {
      final event = ChatEvent.fromJson(jsonData);
      _eventController.add(event);
    }
  }

  /// Handle token expired error - refresh and reconnect
  Future<void> _handleTokenExpired() async {
    // Disconnect current connection
    _pingTimer?.cancel();
    _channel?.sink.close();
    _connectionState = WebSocketConnectionState.disconnected;

    // Try to refresh token
    final refreshed = await _refreshToken();
    if (refreshed) {
      print('WebSocket: Token refreshed, reconnecting...');
      // Reset reconnect attempts since this is a known issue we handled
      _reconnectAttempts = 0;
      // Small delay to ensure token is saved
      await Future.delayed(const Duration(milliseconds: 500));
      // Reconnect with fresh token from storage
      await connect();
    } else {
      print('WebSocket: Token refresh failed, cannot reconnect');
      _connectionState = WebSocketConnectionState.error;
      // Emit error event so UI can handle it (e.g., redirect to login)
      if (!_eventController.isClosed) {
        _eventController.add(ErrorEvent(
          type: 'error',
          timestamp: DateTime.now(),
          brandId: '',
          code: 'AUTH_FAILED',
          message: 'Session expired. Please login again.',
        ));
      }
    }
  }

  /// Handle WebSocket error
  void _handleError(dynamic error) {
    print('WebSocket: Error - $error');
    _connectionState = WebSocketConnectionState.error;
    _scheduleReconnect();
  }

  /// Handle WebSocket disconnect
  void _handleDisconnect() {
    print('WebSocket: Disconnected');
    _connectionState = WebSocketConnectionState.disconnected;
    _pingTimer?.cancel();
    _scheduleReconnect();
  }

  /// Schedule reconnection with exponential backoff
  void _scheduleReconnect() {
    if (_isDisposed) return;

    if (_reconnectAttempts >= WebSocketConfig.maxReconnectAttempts) {
      print('WebSocket: Max reconnect attempts reached');
      _connectionState = WebSocketConnectionState.error;
      return;
    }

    _connectionState = WebSocketConnectionState.reconnecting;
    _reconnectAttempts++;

    // Exponential backoff: 2s, 4s, 8s, 16s, 32s
    final delay = Duration(
      seconds: WebSocketConfig.reconnectDelay.inSeconds *
          pow(2, _reconnectAttempts - 1).toInt(),
    );

    print(
        'WebSocket: Reconnecting in ${delay.inSeconds}s (attempt $_reconnectAttempts)');

    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(delay, () {
      // Always get fresh token from storage when reconnecting
      connect();
    });
  }

  /// Start ping timer for keep-alive
  void _startPingTimer() {
    _pingTimer?.cancel();
    _pingTimer = Timer.periodic(WebSocketConfig.pingInterval, (_) {
      if (isConnected) {
        _sendPing();
      }
    });
  }

  /// Send ping message
  void _sendPing() {
    _lastPingAt = DateTime.now();
    _send({
      'type': 'ping',
      'timestamp': _lastPingAt!.toIso8601String(),
    });
  }

  /// Mark messages as read
  void markAsRead(String conversationId, [List<String>? messageIds]) {
    _send({
      'type': 'mark_read',
      'conversation_id': conversationId,
      if (messageIds != null && messageIds.isNotEmpty)
        'message_ids': messageIds,
    });
  }

  /// Send typing start indicator
  void sendTypingStart(String conversationId) {
    _send({
      'type': 'typing_start',
      'conversation_id': conversationId,
    });
  }

  /// Send typing stop indicator
  void sendTypingStop(String conversationId) {
    _send({
      'type': 'typing_stop',
      'conversation_id': conversationId,
    });
  }

  /// Subscribe to specific conversations
  void subscribe(List<String> conversationIds) {
    _send({
      'type': 'subscribe',
      'conversation_ids': conversationIds,
    });
  }

  /// Unsubscribe from conversations
  void unsubscribe(List<String> conversationIds) {
    _send({
      'type': 'unsubscribe',
      'conversation_ids': conversationIds,
    });
  }

  /// Send message to WebSocket
  void _send(Map<String, dynamic> data) {
    if (isConnected && _channel != null) {
      try {
        final message = jsonEncode(data);
        _channel!.sink.add(message);
        print('WebSocket: Sent - ${data['type']}');
      } catch (e) {
        print('WebSocket: Error sending - $e');
      }
    } else {
      print('WebSocket: Cannot send - not connected');
    }
  }

  /// Disconnect from WebSocket (keeps event stream open for reconnection)
  void disconnect() {
    print('WebSocket: Disconnecting...');
    _pingTimer?.cancel();
    _reconnectTimer?.cancel();
    _channel?.sink.close();
    _channel = null;
    _connectionState = WebSocketConnectionState.disconnected;
    _reconnectAttempts = 0;
    // NOTE: We do NOT close _eventController here - it stays open for reconnection
  }

  /// Dispose resources completely (closes event stream)
  void dispose() {
    print('WebSocket: 🗑️ Disposing service completely');
    _isDisposed = true;
    disconnect();
    _eventController.close();
  }
}

// ============================================================
// RIVERPOD PROVIDERS
// ============================================================

/// Provider for WebSocket service
final chatWebSocketServiceProvider = Provider<ChatWebSocketService>((ref) {
  final service = ChatWebSocketService();
  ref.onDispose(() => service.dispose());
  return service;
});

/// Provider for WebSocket connection state
final webSocketConnectionStateProvider =
    StateProvider<WebSocketConnectionState>((ref) {
  return WebSocketConnectionState.disconnected;
});

/// Provider to initialize WebSocket connection
final initWebSocketProvider = FutureProvider.autoDispose<void>((ref) async {
  final wsService = ref.read(chatWebSocketServiceProvider);
  // connect() will get fresh token from storage automatically
  await wsService.connect();

  // Update connection state
  ref.read(webSocketConnectionStateProvider.notifier).state =
      wsService.connectionState;
});

/// Stream provider for chat events
final chatEventsStreamProvider = StreamProvider<ChatEvent>((ref) {
  final wsService = ref.watch(chatWebSocketServiceProvider);
  return wsService.events;
});

/// Provider for unread count state
class UnreadCountState {
  final int totalUnread;
  final int conversationsWithUnread;
  final Map<String, int> byPlatform;

  const UnreadCountState({
    this.totalUnread = 0,
    this.conversationsWithUnread = 0,
    this.byPlatform = const {},
  });

  UnreadCountState copyWith({
    int? totalUnread,
    int? conversationsWithUnread,
    Map<String, int>? byPlatform,
  }) {
    return UnreadCountState(
      totalUnread: totalUnread ?? this.totalUnread,
      conversationsWithUnread:
          conversationsWithUnread ?? this.conversationsWithUnread,
      byPlatform: byPlatform ?? this.byPlatform,
    );
  }
}

/// StateNotifier for unread counts
class UnreadCountNotifier extends StateNotifier<UnreadCountState> {
  UnreadCountNotifier() : super(const UnreadCountState());

  void updateFromEvent(UnreadCountUpdateEvent event) {
    state = UnreadCountState(
      totalUnread: event.totalUnread,
      conversationsWithUnread: event.conversationsWithUnread,
      byPlatform: event.byPlatform,
    );
  }

  void updateFromSummary(Map<String, dynamic> summary) {
    final byPlatformRaw = summary['by_platform'] as Map<String, dynamic>? ?? {};
    final byPlatform = byPlatformRaw.map(
      (key, value) => MapEntry(key, (value as num?)?.toInt() ?? 0),
    );

    state = UnreadCountState(
      totalUnread: summary['total_unread'] as int? ?? 0,
      conversationsWithUnread:
          summary['conversations_with_unread'] as int? ?? 0,
      byPlatform: byPlatform,
    );
  }

  void decrementUnread(int count) {
    if (state.totalUnread > 0) {
      state = state.copyWith(
        totalUnread: (state.totalUnread - count).clamp(0, state.totalUnread),
      );
    }
  }

  void incrementUnread() {
    state = state.copyWith(
      totalUnread: state.totalUnread + 1,
    );
  }
}

/// Provider for unread count
final unreadCountProvider =
    StateNotifierProvider<UnreadCountNotifier, UnreadCountState>((ref) {
  return UnreadCountNotifier();
});

/// Provider for typing indicators (conversationId -> isTyping)
final typingIndicatorsProvider = StateProvider<Map<String, bool>>((ref) => {});

/// Provider for read receipts (messageId -> isRead)
final readReceiptsProvider = StateProvider<Map<String, bool>>((ref) => {});
