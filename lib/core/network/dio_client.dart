import 'dart:async';
import 'package:dio/dio.dart';
import '../constants/app_constants.dart';
import '../storage/secure_storage.dart';

class DioClient {
  static final DioClient _instance = DioClient._internal();
  factory DioClient() => _instance;
  DioClient._internal();

  late final Dio dio;
  final SecureStorage _storage = SecureStorage();

  // Token refresh lock to prevent multiple simultaneous refresh attempts
  bool _isRefreshing = false;
  final List<Function(String?)> _refreshSubscribers = [];

  void init() {
    dio = Dio(
      BaseOptions(
        baseUrl: AppConstants.apiBaseUrl,
        connectTimeout: AppConstants.connectionTimeout,
        receiveTimeout: AppConstants.receiveTimeout,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    // Add interceptors
    dio.interceptors.add(_authInterceptor());
    dio.interceptors.add(_loggingInterceptor());
    dio.interceptors.add(_errorInterceptor());
  }

  /// Subscribe to token refresh completion
  void _subscribeTokenRefresh(Function(String?) callback) {
    _refreshSubscribers.add(callback);
  }

  /// Notify all subscribers with new token
  void _onTokenRefreshed(String? token) {
    for (var callback in _refreshSubscribers) {
      callback(token);
    }
    _refreshSubscribers.clear();
  }

  // Auth Interceptor - Add JWT token to requests with proper refresh handling
  Interceptor _authInterceptor() {
    return InterceptorsWrapper(
      onRequest: (options, handler) async {
        // Skip adding token for auth endpoints
        if (options.path.contains('/auth/')) {
          return handler.next(options);
        }

        final token = await _storage.getAccessToken();
        if (token != null && token.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        return handler.next(options);
      },
      onError: (error, handler) async {
        // Handle 401 Unauthorized - try to refresh token
        if (error.response?.statusCode == 401 &&
            !error.requestOptions.path.contains('/auth/')) {
          
          // If already refreshing, wait for completion
          if (_isRefreshing) {
            final completer = Completer<Response?>();
            
            _subscribeTokenRefresh((newToken) async {
              if (newToken != null) {
                // Retry with new token
                error.requestOptions.headers['Authorization'] = 'Bearer $newToken';
                try {
                  final response = await dio.fetch(error.requestOptions);
                  completer.complete(response);
                } catch (e) {
                  completer.completeError(e);
                }
              } else {
                completer.completeError(error);
              }
            });
            
            try {
              final response = await completer.future;
              if (response != null) {
                return handler.resolve(response);
              }
            } catch (e) {
              return handler.next(error);
            }
            return handler.next(error);
          }

          _isRefreshing = true;
          
          try {
            final refreshToken = await _storage.getRefreshToken();
            if (refreshToken != null && refreshToken.isNotEmpty) {
              print('🔄 [AUTH] Attempting token refresh...');
              
              // Use a separate Dio instance to avoid interceptor loops
              final refreshDio = Dio(BaseOptions(
                baseUrl: AppConstants.apiBaseUrl,
                connectTimeout: AppConstants.connectionTimeout,
                receiveTimeout: AppConstants.receiveTimeout,
                headers: {
                  'Content-Type': 'application/json',
                  'Accept': 'application/json',
                },
              ));

              final response = await refreshDio.post(
                '/auth/refresh-token',
                data: {'refresh_token': refreshToken},
              );

              if (response.statusCode == 200) {
                final newAccessToken = response.data['access_token'] as String?;
                final newRefreshToken = response.data['refresh_token'] as String?;

                if (newAccessToken != null) {
                  await _storage.saveAccessToken(newAccessToken);
                  if (newRefreshToken != null) {
                    await _storage.saveRefreshToken(newRefreshToken);
                  }
                  
                  print('✅ [AUTH] Token refreshed successfully');
                  
                  // Notify waiting requests
                  _onTokenRefreshed(newAccessToken);
                  
                  _isRefreshing = false;

                  // Retry the original request with new token
                  error.requestOptions.headers['Authorization'] =
                      'Bearer $newAccessToken';
                  return handler.resolve(await dio.fetch(error.requestOptions));
                }
              }
            }
            
            // Refresh failed
            print('❌ [AUTH] Token refresh failed');
            _onTokenRefreshed(null);
            _isRefreshing = false;
            
          } catch (e) {
            print('❌ [AUTH] Token refresh error: $e');
            // Refresh failed, clear auth
            await _storage.clearAuth();
            _onTokenRefreshed(null);
            _isRefreshing = false;
          }
        }
        return handler.next(error);
      },
    );
  }

  // Logging Interceptor
  Interceptor _loggingInterceptor() {
    return InterceptorsWrapper(
      onRequest: (options, handler) {
        print('REQUEST[${options.method}] => PATH: ${options.path}');
        if (options.queryParameters.isNotEmpty) {
          print('  QUERY: ${options.queryParameters}');
        }
        return handler.next(options);
      },
      onResponse: (response, handler) {
        print(
          'RESPONSE[${response.statusCode}] => PATH: ${response.requestOptions.path}',
        );
        
        // Detailed logging for conversations endpoint
        if (response.requestOptions.path.contains('/conversations')) {
          print('  📋 CONVERSATIONS API RESPONSE:');
          print('  Response Type: ${response.data.runtimeType}');
          if (response.data is Map) {
            print('  Response Keys: ${(response.data as Map).keys.toList()}');
            final data = response.data as Map;
            if (data.containsKey('data')) {
              final dataValue = data['data'];
              print('  "data" Type: ${dataValue.runtimeType}');
              if (dataValue is List) {
                print('  "data" Length: ${dataValue.length}');
                if (dataValue.isNotEmpty) {
                  print('  First item keys: ${(dataValue[0] as Map).keys.toList()}');
                }
              }
            }
            if (data.containsKey('conversations')) {
              final convsValue = data['conversations'];
              print('  "conversations" Type: ${convsValue.runtimeType}');
              if (convsValue is List) {
                print('  "conversations" Length: ${convsValue.length}');
              }
            }
          } else if (response.data is List) {
            print('  Direct Array Length: ${(response.data as List).length}');
          }
        }
        
        return handler.next(response);
      },
      onError: (error, handler) {
        print(
          'ERROR[${error.response?.statusCode}] => PATH: ${error.requestOptions.path}',
        );
        print('ERROR MESSAGE: ${error.message}');
        if (error.response?.data != null) {
          print('ERROR DATA: ${error.response?.data}');
        }
        return handler.next(error);
      },
    );
  }

  // Error Interceptor
  Interceptor _errorInterceptor() {
    return InterceptorsWrapper(
      onError: (error, handler) {
        String errorMessage = 'An error occurred';

        if (error.type == DioExceptionType.connectionTimeout ||
            error.type == DioExceptionType.receiveTimeout) {
          errorMessage = 'Connection timeout. Please try again.';
        } else if (error.type == DioExceptionType.connectionError) {
          errorMessage = 'No internet connection';
        } else if (error.response != null) {
          // Check if response is HTML (ngrok interstitial page or error page)
          final responseData = error.response?.data;
          final isHtmlResponse = responseData is String && 
              (responseData.contains('<!DOCTYPE html') || 
               responseData.contains('<html'));
          
          if (isHtmlResponse) {
            // ngrok or proxy returned HTML - likely a connection/tunnel issue
            print('⚠️ [DIO] Received HTML response instead of JSON - possible ngrok tunnel issue');
            errorMessage = 'Server connection issue. Please wait and retry.';
          } else {
            // Normal JSON error response
            switch (error.response?.statusCode) {
              case 400:
                errorMessage = _extractErrorMessage(responseData) ?? 'Bad request';
                break;
              case 401:
                errorMessage = 'Unauthorized. Please login again.';
                break;
              case 403:
                errorMessage = 'Access forbidden';
                break;
              case 404:
                errorMessage = 'Resource not found';
                break;
              case 500:
                errorMessage = 'Server error. Please try again later.';
                break;
              default:
                errorMessage =
                    _extractErrorMessage(responseData) ?? 'Something went wrong';
            }
          }
        }

        error = DioException(
          requestOptions: error.requestOptions,
          response: error.response,
          type: error.type,
          error: errorMessage,
        );

        return handler.next(error);
      },
    );
  }

  /// Safely extract error message from response data
  String? _extractErrorMessage(dynamic data) {
    if (data == null) return null;
    if (data is Map) {
      return data['error']?.toString() ?? data['message']?.toString();
    }
    if (data is String && !data.contains('<html')) {
      return data;
    }
    return null;
  }
}
