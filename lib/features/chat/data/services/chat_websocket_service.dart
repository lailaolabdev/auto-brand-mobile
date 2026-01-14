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
      'wss://90e5200a4d97.ngrok-free.app'; // ngrok tunnel (use ws:// for local, wss:// for ngrok)

  // Heartbeat settings
  static const Duration pingInterval = Duration(seconds: 30);
  static const Duration pongTimeout =
      Duration(seconds: 10); // NEW: Timeout for pong response

  // Reconnection settings (exponential backoff)
  static const Duration initialReconnectDelay = Duration(seconds: 1);
  static const Duration maxReconnectDelay = Duration(seconds: 30);
  static const int maxReconnectAttempts = 10; // Increased from 5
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
///
/// Features (based on industry standards like Slack/Discord):
/// - Automatic reconnection with exponential backoff
/// - Heartbeat monitoring with timeout detection
/// - Sync notifications on reconnect
/// - Connection state management
class ChatWebSocketService {
  WebSocketChannel? _channel;
  Timer? _pingTimer;
  Timer? _pongTimeoutTimer; // NEW: Timeout timer for pong response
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
  DateTime? _lastMessageTime; // NEW: Track last message for sync
  bool _isRefreshingToken = false;
  bool _isDisposed = false;
  bool _shouldReconnect = true; // NEW: Flag to control auto-reconnect

  // NEW: Callbacks for sync handling
  Function(List<String> conversationIds)? onSyncRequired;

  /// Stream of chat events - always available, never null
  Stream<ChatEvent> get events => _eventController.stream;

  /// Current connection state
  WebSocketConnectionState get connectionState => _connectionState;

  /// Whether currently connected
  bool get isConnected =>
      _connectionState == WebSocketConnectionState.connected;

  /// Last time a message was received (for sync purposes)
  DateTime? get lastMessageTime => _lastMessageTime;

  /// Constructor - logs initialization for debugging
  ChatWebSocketService() {
    print(
        'WebSocket: 🚀 Service initialized - event stream ready for listeners');
  }

  /// Connect to WebSocket server using FRESH token from storage
  /// Set shouldReconnect to true for normal connections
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

    _shouldReconnect = true; // Enable auto-reconnect on new connection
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

    // Track last message time for ALL messages (for sync purposes)
    _lastMessageTime = DateTime.now();

    // Cancel pong timeout on ANY message received (connection is alive)
    _pongTimeoutTimer?.cancel();

    try {
      final jsonData = jsonDecode(data as String) as Map<String, dynamic>;
      final eventType = jsonData['type'] as String?;
      print('WebSocket: ═══════════════════════════════════════════');
      print('WebSocket: Received - $eventType');

      // Handle 'connected' event with sync hints (NEW!)
      if (eventType == 'connected') {
        _handleConnectedEvent(jsonData);
        return;
      }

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

      // Handle pong for keep-alive - no need to do anything special
      // since we already cancelled the timeout timer above
      if (event is PongEvent) {
        print('WebSocket: ✅ Received pong - connection is alive');
      }
    } catch (e, stackTrace) {
      print('WebSocket: ❌ Error parsing message - $e');
      print('WebSocket: StackTrace: $stackTrace');
      print('WebSocket: Raw message: $data');
    }
  }

  /// Handle 'connected' event from server (NEW!)
  /// Server may include sync_required and conversations_to_sync for missed messages
  void _handleConnectedEvent(Map<String, dynamic> jsonData) {
    print('WebSocket: ✅ Connected event received');

    final syncRequired = jsonData['sync_required'] as bool? ?? false;
    final conversationsToSync = jsonData['conversations_to_sync'] as List?;

    if (syncRequired &&
        conversationsToSync != null &&
        conversationsToSync.isNotEmpty) {
      final convIds = conversationsToSync.cast<String>();
      print(
          'WebSocket: 📥 Sync required for ${convIds.length} conversations: $convIds');

      // Notify callback if registered
      onSyncRequired?.call(convIds);

      // Also emit as a connected event with sync info
      if (!_eventController.isClosed) {
        _eventController.add(ConnectedEvent(
          type: 'connected',
          timestamp: DateTime.now(),
          brandId: jsonData['brand_id'] as String? ?? '',
          message: jsonData['message'] as String? ?? 'Connected',
          syncRequired: syncRequired,
          conversationsToSync: convIds,
        ));
      }
    } else {
      print('WebSocket: No sync required');
      if (!_eventController.isClosed) {
        _eventController.add(ConnectedEvent(
          type: 'connected',
          timestamp: DateTime.now(),
          brandId: jsonData['brand_id'] as String? ?? '',
          message: jsonData['message'] as String? ?? 'Connected',
        ));
      }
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
    print('WebSocket: 🔴 Disconnected');
    _connectionState = WebSocketConnectionState.disconnected;
    _pingTimer?.cancel();
    _pongTimeoutTimer?.cancel();

    // Only auto-reconnect if flag is set
    if (_shouldReconnect) {
      _scheduleReconnect();
    } else {
      print('WebSocket: Auto-reconnect disabled, not reconnecting');
    }
  }

  /// Schedule reconnection with exponential backoff (industry standard pattern)
  void _scheduleReconnect() {
    if (_isDisposed) return;
    if (!_shouldReconnect) return;

    if (_reconnectAttempts >= WebSocketConfig.maxReconnectAttempts) {
      print(
          'WebSocket: ❌ Max reconnect attempts reached ($_reconnectAttempts)');
      _connectionState = WebSocketConnectionState.error;
      _notifyConnectionFailed();
      return;
    }

    _connectionState = WebSocketConnectionState.reconnecting;
    _reconnectAttempts++;

    // Exponential backoff: 1s, 2s, 4s, 8s, 16s, 30s (max)
    final delaySeconds = min(
      pow(2, _reconnectAttempts - 1).toInt(),
      WebSocketConfig.maxReconnectDelay.inSeconds,
    );
    final delay = Duration(seconds: delaySeconds);

    print(
        'WebSocket: 🔄 Reconnecting in ${delay.inSeconds}s (attempt $_reconnectAttempts/${WebSocketConfig.maxReconnectAttempts})');

    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(delay, () async {
      // Refresh token before reconnecting (may have expired during backoff)
      final newToken = await _refreshTokenIfNeeded();
      if (newToken != null || await _storage.getAccessToken() != null) {
        // Reconnect with fresh token from storage
        connect();
      } else {
        // Token refresh failed, notify app to re-login
        print('WebSocket: Token refresh failed, notifying auth failure');
        _notifyAuthFailed();
      }
    });
  }

  /// Refresh token if close to expiry
  Future<String?> _refreshTokenIfNeeded() async {
    // For now, just try to refresh - the _refreshToken method handles deduplication
    final success = await _refreshToken();
    if (success) {
      return await _storage.getAccessToken();
    }
    return null;
  }

  /// Notify listeners that connection failed after max retries
  void _notifyConnectionFailed() {
    if (!_eventController.isClosed) {
      _eventController.add(ErrorEvent(
        type: 'error',
        timestamp: DateTime.now(),
        brandId: '',
        code: 'CONNECTION_FAILED',
        message:
            'Unable to connect after ${WebSocketConfig.maxReconnectAttempts} attempts',
      ));
    }
  }

  /// Notify listeners that authentication failed
  void _notifyAuthFailed() {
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

  /// Start ping timer for keep-alive with timeout monitoring
  void _startPingTimer() {
    _pingTimer?.cancel();
    _pongTimeoutTimer?.cancel();

    _pingTimer = Timer.periodic(WebSocketConfig.pingInterval, (_) {
      if (isConnected) {
        _sendPing();
      }
    });

    print(
        'WebSocket: ⏱️ Heartbeat monitoring started (interval: ${WebSocketConfig.pingInterval.inSeconds}s)');
  }

  /// Send ping message with timeout monitoring
  void _sendPing() {
    _lastPingAt = DateTime.now();
    _send({
      'type': 'ping',
      'timestamp': _lastPingAt!.toIso8601String(),
    });

    // Start timeout timer - if no response within timeout, connection is dead
    _pongTimeoutTimer?.cancel();
    _pongTimeoutTimer = Timer(WebSocketConfig.pongTimeout, () {
      print(
          'WebSocket: ⚠️ Pong timeout after ${WebSocketConfig.pongTimeout.inSeconds}s - connection may be dead');

      // Force close and reconnect
      _channel?.sink.close();
      _channel = null;
      _connectionState = WebSocketConnectionState.disconnected;
      _pingTimer?.cancel();

      // Schedule reconnect
      _handleDisconnect();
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
  /// Use this for intentional disconnects (e.g., app going to background)
  void disconnect() {
    print('WebSocket: 🔌 Disconnecting...');
    _shouldReconnect =
        false; // Disable auto-reconnect on intentional disconnect
    _pingTimer?.cancel();
    _pongTimeoutTimer?.cancel();
    _reconnectTimer?.cancel();
    _channel?.sink.close();
    _channel = null;
    _connectionState = WebSocketConnectionState.disconnected;
    _reconnectAttempts = 0;
    // NOTE: We do NOT close _eventController here - it stays open for reconnection
  }

  /// Stop any pending reconnection attempts
  void stopReconnecting() {
    print('WebSocket: Stopping reconnection attempts');
    _shouldReconnect = false;
    _reconnectTimer?.cancel();
    _reconnectAttempts = 0;
  }

  /// Reset reconnection state (call before intentionally reconnecting)
  void resetReconnectState() {
    _reconnectAttempts = 0;
    _shouldReconnect = true;
  }

  /// Dispose resources completely (closes event stream)
  void dispose() {
    print('WebSocket: 🗑️ Disposing service completely');
    _isDisposed = true;
    _shouldReconnect = false;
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

// ============================================================
// NOTE: All chat state management is centralized in:
// lib/features/chat/data/providers/chat_realtime_provider.dart
//
// Use these providers for UI:
// - chatRealtimeProvider (main state notifier)
// - totalUnreadProvider (unread badge count)
// - isChatConnectedProvider (connection status)
// - conversationsListProvider (conversation list)
// - typingIndicatorsProvider (typing status)
// - conversationMessagesProvider (messages per conversation)
// ============================================================
