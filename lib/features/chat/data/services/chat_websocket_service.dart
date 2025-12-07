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
class ChatWebSocketService {
  WebSocketChannel? _channel;
  StreamController<ChatEvent>? _eventController;
  Timer? _pingTimer;
  Timer? _reconnectTimer;
  String? _accessToken;

  WebSocketConnectionState _connectionState =
      WebSocketConnectionState.disconnected;
  int _reconnectAttempts = 0;
  DateTime? _lastPingAt;

  /// Stream of chat events
  Stream<ChatEvent> get events =>
      _eventController?.stream ?? const Stream.empty();

  /// Current connection state
  WebSocketConnectionState get connectionState => _connectionState;

  /// Whether currently connected
  bool get isConnected =>
      _connectionState == WebSocketConnectionState.connected;

  /// Connect to WebSocket server
  Future<void> connect(String accessToken) async {
    if (_connectionState == WebSocketConnectionState.connecting ||
        _connectionState == WebSocketConnectionState.connected) {
      print('WebSocket: Already connected or connecting');
      return;
    }

    _accessToken = accessToken;
    _connectionState = WebSocketConnectionState.connecting;
    _eventController = StreamController<ChatEvent>.broadcast();

    // Debug: Log token info (first 50 chars only for security)
    final tokenPreview = accessToken.length > 50
        ? '${accessToken.substring(0, 50)}...'
        : accessToken;
    print('WebSocket: Token preview: $tokenPreview');

    // Step 1: Validate token with REST API first
    print('WebSocket: Validating token with REST API...');
    final isTokenValid = await _validateToken(accessToken);
    if (!isTokenValid) {
      print('WebSocket: ❌ Token validation failed, aborting connection');
      _connectionState = WebSocketConnectionState.error;
      return;
    }
    print('WebSocket: ✅ Token is valid');

    try {
      final uri =
          Uri.parse('${WebSocketConfig.wsBaseUrl}/ws?token=$accessToken');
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

      print('WebSocket: Connected successfully');
    } catch (e) {
      print('WebSocket: Connection error - $e');
      _connectionState = WebSocketConnectionState.error;
      _handleError(e);
    }
  }

  /// Validate access token by calling REST API
  /// Uses /brands/current which is a reliable authenticated endpoint
  Future<bool> _validateToken(String accessToken) async {
    try {
      final dio = DioClient().dio;
      // Use /brands/current instead of /me - more reliable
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

  /// Handle incoming message
  void _handleMessage(dynamic data) {
    try {
      final jsonData = jsonDecode(data as String) as Map<String, dynamic>;
      final eventType = jsonData['type'] as String?;
      print('WebSocket: Received - $eventType');

      // Log full error details if it's an error event
      if (eventType == 'error') {
        final errorCode = jsonData['code'] ?? 'unknown';
        final errorMessage = jsonData['message'] ?? 'No message';
        print('WebSocket: ❌ Error event received!');
        print('WebSocket: Error code: $errorCode');
        print('WebSocket: Error message: $errorMessage');
        print('WebSocket: Full error data: $jsonData');
      }

      final event = ChatEvent.fromJson(jsonData);
      _eventController?.add(event);

      // Handle pong for keep-alive logging
      if (event is PongEvent) {
        print('WebSocket: Received pong at ${DateTime.now()}');
      }
    } catch (e) {
      print('WebSocket: Error parsing message - $e');
      print('WebSocket: Raw message: $data');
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
    if (_reconnectAttempts >= WebSocketConfig.maxReconnectAttempts) {
      print('WebSocket: Max reconnect attempts reached');
      _connectionState = WebSocketConnectionState.error;
      return;
    }

    if (_accessToken == null) {
      print('WebSocket: No access token for reconnect');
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
      if (_accessToken != null) {
        connect(_accessToken!);
      }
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

  /// Disconnect from WebSocket
  void disconnect() {
    print('WebSocket: Disconnecting...');
    _pingTimer?.cancel();
    _reconnectTimer?.cancel();
    _channel?.sink.close();
    _eventController?.close();
    _connectionState = WebSocketConnectionState.disconnected;
    _accessToken = null;
    _reconnectAttempts = 0;
  }

  /// Dispose resources
  void dispose() {
    disconnect();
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
  final storage = SecureStorage();
  final token = await storage.getAccessToken();

  if (token != null) {
    final wsService = ref.read(chatWebSocketServiceProvider);
    await wsService.connect(token);

    // Update connection state
    ref.read(webSocketConnectionStateProvider.notifier).state =
        wsService.connectionState;
  }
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
