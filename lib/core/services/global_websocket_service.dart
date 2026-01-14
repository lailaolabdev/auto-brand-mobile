import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../constants/app_constants.dart';
import '../storage/secure_storage.dart';
import '../network/dio_client.dart';

/// Global WebSocket service for the entire app
/// This is a SINGLE GLOBAL INSTANCE (industry standard pattern)
/// 
/// Used for:
/// - Content plan progress updates
/// - Chat notifications
/// - Real-time updates
class GlobalWebSocketService {
  static final GlobalWebSocketService _instance = GlobalWebSocketService._internal();
  factory GlobalWebSocketService() => _instance;
  GlobalWebSocketService._internal();

  WebSocketChannel? _channel;
  Timer? _pingTimer;
  Timer? _pongTimeoutTimer;
  Timer? _reconnectTimer;
  final SecureStorage _storage = SecureStorage();

  /// Event stream for all WebSocket events
  final StreamController<WebSocketEvent> _eventController =
      StreamController<WebSocketEvent>.broadcast();

  WebSocketConnectionState _connectionState = WebSocketConnectionState.disconnected;
  int _reconnectAttempts = 0;
  bool _isDisposed = false;
  bool _shouldReconnect = true;

  // Configuration
  static const Duration _pingInterval = Duration(seconds: 30);
  static const Duration _pongTimeout = Duration(seconds: 10);
  static const Duration _initialReconnectDelay = Duration(seconds: 1);
  static const Duration _maxReconnectDelay = Duration(seconds: 30);
  static const int _maxReconnectAttempts = 10;

  /// Stream of all WebSocket events
  Stream<WebSocketEvent> get events => _eventController.stream;

  /// Current connection state
  WebSocketConnectionState get connectionState => _connectionState;

  /// Whether currently connected
  bool get isConnected => _connectionState == WebSocketConnectionState.connected;

  /// Connect to WebSocket server
  Future<void> connect() async {
    if (_isDisposed) {
      print('🔌 [GLOBAL_WS] Service is disposed, cannot connect');
      return;
    }

    if (_connectionState == WebSocketConnectionState.connecting ||
        _connectionState == WebSocketConnectionState.connected) {
      print('🔌 [GLOBAL_WS] Already connected or connecting');
      return;
    }

    _shouldReconnect = true;
    _connectionState = WebSocketConnectionState.connecting;
    print('🔌 [GLOBAL_WS] Connecting...');

    final accessToken = await _storage.getAccessToken();
    if (accessToken == null) {
      print('🔌 [GLOBAL_WS] No access token available');
      _connectionState = WebSocketConnectionState.error;
      return;
    }

    try {
      // Construct WebSocket URL from API base URL
      final wsUrl = AppConstants.apiBaseUrl
          .replaceFirst('https://', 'wss://')
          .replaceFirst('http://', 'ws://')
          .replaceFirst('/api/v1', '');
      
      final uri = Uri.parse('$wsUrl/ws?token=$accessToken');
      print('🔌 [GLOBAL_WS] Connecting to: $wsUrl/ws');

      _channel = WebSocketChannel.connect(uri);

      _channel!.stream.listen(
        _handleMessage,
        onError: _handleError,
        onDone: _handleDisconnect,
        cancelOnError: false,
      );

      _connectionState = WebSocketConnectionState.connected;
      _reconnectAttempts = 0;
      _startPingTimer();

      print('🔌 [GLOBAL_WS] ✅ Connected successfully');
    } catch (e) {
      print('🔌 [GLOBAL_WS] Connection error: $e');
      _connectionState = WebSocketConnectionState.error;
      _handleError(e);
    }
  }

  /// Handle incoming WebSocket message
  void _handleMessage(dynamic data) {
    if (_isDisposed) return;

    _pongTimeoutTimer?.cancel();

    try {
      final jsonData = jsonDecode(data as String) as Map<String, dynamic>;
      final eventType = jsonData['type'] as String?;
      
      print('🔌 [GLOBAL_WS] Received: $eventType');

      // Parse and emit event
      final event = WebSocketEvent.fromJson(jsonData);
      if (!_eventController.isClosed) {
        _eventController.add(event);
      }

    } catch (e) {
      print('🔌 [GLOBAL_WS] Error parsing message: $e');
    }
  }

  /// Handle WebSocket error
  void _handleError(dynamic error) {
    print('🔌 [GLOBAL_WS] Error: $error');
    _connectionState = WebSocketConnectionState.error;
    _scheduleReconnect();
  }

  /// Handle WebSocket disconnect
  void _handleDisconnect() {
    print('🔌 [GLOBAL_WS] Disconnected');
    _connectionState = WebSocketConnectionState.disconnected;
    _pingTimer?.cancel();
    _pongTimeoutTimer?.cancel();

    if (_shouldReconnect) {
      _scheduleReconnect();
    }
  }

  /// Schedule reconnection with exponential backoff
  void _scheduleReconnect() {
    if (_isDisposed || !_shouldReconnect) return;

    if (_reconnectAttempts >= _maxReconnectAttempts) {
      print('🔌 [GLOBAL_WS] Max reconnect attempts reached');
      _connectionState = WebSocketConnectionState.error;
      return;
    }

    _connectionState = WebSocketConnectionState.reconnecting;
    _reconnectAttempts++;

    final delaySeconds = min(
      pow(2, _reconnectAttempts - 1).toInt(),
      _maxReconnectDelay.inSeconds,
    );
    final delay = Duration(seconds: delaySeconds);

    print('🔌 [GLOBAL_WS] Reconnecting in ${delay.inSeconds}s (attempt $_reconnectAttempts/$_maxReconnectAttempts)');

    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(delay, () => connect());
  }

  /// Start ping timer
  void _startPingTimer() {
    _pingTimer?.cancel();
    _pingTimer = Timer.periodic(_pingInterval, (_) {
      if (isConnected) {
        _sendPing();
      }
    });
  }

  /// Send ping message
  void _sendPing() {
    _send({'type': 'ping', 'timestamp': DateTime.now().toIso8601String()});

    _pongTimeoutTimer?.cancel();
    _pongTimeoutTimer = Timer(_pongTimeout, () {
      print('🔌 [GLOBAL_WS] Pong timeout - reconnecting');
      _channel?.sink.close();
      _connectionState = WebSocketConnectionState.disconnected;
      _handleDisconnect();
    });
  }

  /// Send message to WebSocket
  void _send(Map<String, dynamic> data) {
    if (isConnected && _channel != null) {
      try {
        _channel!.sink.add(jsonEncode(data));
      } catch (e) {
        print('🔌 [GLOBAL_WS] Error sending: $e');
      }
    }
  }

  /// Subscribe to content plan updates
  void subscribeToContentPlan(String planId) {
    _send({
      'type': 'subscribe',
      'channel': 'content_plan',
      'plan_id': planId,
    });
  }

  /// Unsubscribe from content plan updates  
  void unsubscribeFromContentPlan(String planId) {
    _send({
      'type': 'unsubscribe',
      'channel': 'content_plan',
      'plan_id': planId,
    });
  }

  /// Disconnect from WebSocket
  void disconnect() {
    print('🔌 [GLOBAL_WS] Disconnecting...');
    _shouldReconnect = false;
    _pingTimer?.cancel();
    _pongTimeoutTimer?.cancel();
    _reconnectTimer?.cancel();
    _channel?.sink.close();
    _channel = null;
    _connectionState = WebSocketConnectionState.disconnected;
    _reconnectAttempts = 0;
  }

  /// Dispose the service (only call on app exit)
  void dispose() {
    print('🔌 [GLOBAL_WS] Disposing...');
    _isDisposed = true;
    disconnect();
    _eventController.close();
  }
}

/// WebSocket connection states
enum WebSocketConnectionState {
  disconnected,
  connecting,
  connected,
  reconnecting,
  error,
}

/// Base WebSocket event
class WebSocketEvent {
  final String type;
  final DateTime timestamp;
  final Map<String, dynamic> data;

  WebSocketEvent({
    required this.type,
    required this.timestamp,
    required this.data,
  });

  factory WebSocketEvent.fromJson(Map<String, dynamic> json) {
    final type = json['type'] as String? ?? 'unknown';
    
    return WebSocketEvent(
      type: type,
      timestamp: json['timestamp'] != null 
          ? DateTime.tryParse(json['timestamp'] as String) ?? DateTime.now()
          : DateTime.now(),
      data: json,
    );
  }

  // Convenience getters for content plan events
  bool get isContentPlanUpdate => type == 'content_plan_progress' || type == 'content_plan_completed';
  
  String? get planId => data['plan_id'] as String?;
  String? get status => data['status'] as String?;
  int? get progressPercentage => data['progress_percentage'] as int?;
  int? get postsGenerated => data['posts_generated'] as int?;
  int? get postsCount => data['posts_count'] as int?;
  String? get currentTheme => data['current_theme'] as String?;
  String? get message => data['message'] as String?;
}

// ============================================================================
// RIVERPOD PROVIDERS
// ============================================================================

/// Single global instance of WebSocket service
final globalWebSocketServiceProvider = Provider<GlobalWebSocketService>((ref) {
  // Return the singleton instance
  return GlobalWebSocketService();
});

/// Stream of WebSocket events
final globalWebSocketEventsProvider = StreamProvider<WebSocketEvent>((ref) {
  final service = ref.watch(globalWebSocketServiceProvider);
  return service.events;
});

/// WebSocket connection state
final globalWebSocketConnectionStateProvider = Provider<WebSocketConnectionState>((ref) {
  final service = ref.watch(globalWebSocketServiceProvider);
  return service.connectionState;
});

/// Content plan progress events (filtered stream)
final contentPlanProgressProvider = StreamProvider.family<WebSocketEvent?, String>((ref, planId) {
  final service = ref.watch(globalWebSocketServiceProvider);
  return service.events.where((event) => 
    event.isContentPlanUpdate && event.planId == planId
  );
});


