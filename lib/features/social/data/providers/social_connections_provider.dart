import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../models/social_page_model.dart';

/// State class for social connections
class SocialConnectionsState {
  final List<PageConnection> connections;
  final bool isLoading;
  final String? error;

  const SocialConnectionsState({
    this.connections = const [],
    this.isLoading = false,
    this.error,
  });

  SocialConnectionsState copyWith({
    List<PageConnection>? connections,
    bool? isLoading,
    String? error,
  }) {
    return SocialConnectionsState(
      connections: connections ?? this.connections,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }

  // Convenience getters
  List<PageConnection> get facebookConnections =>
      connections.where((c) => c.platform == 'facebook').toList();

  List<PageConnection> get instagramConnections =>
      connections.where((c) => c.platform == 'instagram').toList();

  List<PageConnection> get tiktokConnections =>
      connections.where((c) => c.platform == 'tiktok').toList();

  int get facebookCount =>
      facebookConnections.where((c) => c.isConnected).length;

  int get instagramCount =>
      instagramConnections.where((c) => c.isConnected).length;

  int get expiredCount => connections.where((c) => c.isExpired).length;

  bool get hasAnyConnections => connections.isNotEmpty;

  bool get hasExpiredConnections => expiredCount > 0;
}

/// StateNotifier for managing social connections
class SocialConnectionsNotifier extends StateNotifier<SocialConnectionsState> {
  SocialConnectionsNotifier() : super(const SocialConnectionsState());

  final _dio = DioClient().dio;

  /// Load all connected pages from API
  Future<void> loadConnections() async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final response = await _dio.get('/brands/current/social/pages');
      final data = response.data['data'] as List? ?? [];
      final connections = data.map((e) => PageConnection.fromJson(e)).toList();

      state = state.copyWith(
        connections: connections,
        isLoading: false,
      );
    } on DioException catch (e) {
      print('ERROR - Loading Connections: $e');
      // 404 means no connections yet, not an error
      if (e.response?.statusCode == 404) {
        state = state.copyWith(connections: [], isLoading: false);
      } else {
        state = state.copyWith(
          isLoading: false,
          error: e.response?.data['error'] ?? 'Failed to load connections',
        );
      }
    }
  }

  /// Connect selected pages
  Future<bool> connectPages({
    required String accessToken,
    required List<PageToConnect> pages,
  }) async {
    try {
      final request = ConnectPagesRequest(
        accessToken: accessToken,
        pages: pages,
      );

      await _dio.post(
        '/brands/current/social/connect-pages',
        data: request.toJson(),
      );

      // Reload connections after successful connect
      await loadConnections();
      return true;
    } on DioException catch (e) {
      print('ERROR - Connecting Pages: $e');
      state = state.copyWith(
        error: e.response?.data['error'] ?? 'Failed to connect pages',
      );
      return false;
    }
  }

  /// Update page settings (AI enabled, auto-post enabled)
  Future<bool> updatePageSettings(
    String connectionId, {
    bool? aiEnabled,
    bool? autoPostEnabled,
  }) async {
    try {
      final data = <String, dynamic>{};
      if (aiEnabled != null) data['ai_enabled'] = aiEnabled;
      if (autoPostEnabled != null) data['auto_post_enabled'] = autoPostEnabled;

      await _dio.patch(
        '/brands/current/social/pages/$connectionId',
        data: data,
      );

      // Update local state immediately for better UX
      final updatedConnections = state.connections.map((conn) {
        if (conn.connectionId == connectionId) {
          return PageConnection(
            connectionId: conn.connectionId,
            platform: conn.platform,
            pageId: conn.pageId,
            pageName: conn.pageName,
            pictureUrl: conn.pictureUrl,
            category: conn.category,
            followersCount: conn.followersCount,
            status: conn.status,
            aiEnabled: aiEnabled ?? conn.aiEnabled,
            autoPostEnabled: autoPostEnabled ?? conn.autoPostEnabled,
            connectedAt: conn.connectedAt,
            lastActivityAt: conn.lastActivityAt,
            linkedFacebookPageId: conn.linkedFacebookPageId,
            stats: conn.stats,
          );
        }
        return conn;
      }).toList();

      state = state.copyWith(connections: updatedConnections);
      return true;
    } on DioException catch (e) {
      print('ERROR - Updating Settings: $e');
      state = state.copyWith(
        error: e.response?.data['error'] ?? 'Failed to update settings',
      );
      return false;
    }
  }

  /// Disconnect a page
  Future<bool> disconnectPage(
    String connectionId, {
    bool disconnectLinkedInstagram = false,
  }) async {
    try {
      await _dio.delete(
        '/brands/current/social/pages/$connectionId',
        data: disconnectLinkedInstagram
            ? {'disconnect_linked_instagram': true}
            : null,
      );

      // Remove from local state immediately
      final updatedConnections = state.connections
          .where((c) => c.connectionId != connectionId)
          .toList();

      // If disconnecting linked Instagram too, remove those as well
      if (disconnectLinkedInstagram) {
        final disconnectedPage = state.connections.firstWhere(
          (c) => c.connectionId == connectionId,
          orElse: () => PageConnection(
            connectionId: '',
            platform: '',
            pageId: '',
            pageName: '',
          ),
        );
        if (disconnectedPage.pageId.isNotEmpty) {
          updatedConnections.removeWhere(
            (c) => c.linkedFacebookPageId == disconnectedPage.pageId,
          );
        }
      }

      state = state.copyWith(connections: updatedConnections);
      return true;
    } on DioException catch (e) {
      print('ERROR - Disconnecting Page: $e');
      state = state.copyWith(
        error: e.response?.data['error'] ?? 'Failed to disconnect page',
      );
      return false;
    }
  }

  /// Reconnect a page with expired token
  Future<bool> reconnectPage(String connectionId, String accessToken) async {
    try {
      await _dio.post(
        '/brands/current/social/pages/$connectionId/reconnect',
        data: {'access_token': accessToken},
      );

      // Reload to get updated status
      await loadConnections();
      return true;
    } on DioException catch (e) {
      print('ERROR - Reconnecting Page: $e');
      state = state.copyWith(
        error: e.response?.data['error'] ?? 'Failed to reconnect page',
      );
      return false;
    }
  }

  /// Clear any error
  void clearError() {
    state = state.copyWith(error: null);
  }
}

/// Provider for social connections state
final socialConnectionsProvider =
    StateNotifierProvider<SocialConnectionsNotifier, SocialConnectionsState>(
  (ref) => SocialConnectionsNotifier(),
);

/// Provider for available Facebook pages (after login)
class AvailablePagesState {
  final List<FacebookPage> pages;
  final bool isLoading;
  final String? error;
  final String? userName;

  const AvailablePagesState({
    this.pages = const [],
    this.isLoading = false,
    this.error,
    this.userName,
  });

  AvailablePagesState copyWith({
    List<FacebookPage>? pages,
    bool? isLoading,
    String? error,
    String? userName,
  }) {
    return AvailablePagesState(
      pages: pages ?? this.pages,
      isLoading: isLoading ?? this.isLoading,
      error: error,
      userName: userName ?? this.userName,
    );
  }
}

class AvailablePagesNotifier extends StateNotifier<AvailablePagesState> {
  AvailablePagesNotifier() : super(const AvailablePagesState());

  final _dio = DioClient().dio;

  /// Load available pages from Facebook
  Future<void> loadAvailablePages(String accessToken) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final response = await _dio.post(
        '/brands/current/social/facebook/available-pages',
        data: {'access_token': accessToken},
      );

      final data = response.data['data'] as List? ?? [];
      final pages = data.map((e) => FacebookPage.fromJson(e)).toList();
      final userName = response.data['user_name'] as String?;

      state = state.copyWith(
        pages: pages,
        userName: userName,
        isLoading: false,
      );
    } on DioException catch (e) {
      print('ERROR - Loading Available Pages: $e');
      state = state.copyWith(
        isLoading: false,
        error: e.response?.data['error'] ?? 'Failed to load pages',
      );
    }
  }

  /// Clear state
  void clear() {
    state = const AvailablePagesState();
  }
}

final availablePagesProvider =
    StateNotifierProvider<AvailablePagesNotifier, AvailablePagesState>(
  (ref) => AvailablePagesNotifier(),
);
