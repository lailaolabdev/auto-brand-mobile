import 'dart:io';
import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../models/instant_post_model.dart';

/// Repository for instant post API calls
class InstantPostRepository {
  final Dio _dio = DioClient().dio;

  /// Check if a social connection exists for instant posting
  Future<ConnectionCheckResponse> checkSocialConnection({
    String platform = 'facebook',
  }) async {
    try {
      final response = await _dio.get(
        '/brands/current/instant-post/check-connection',
        queryParameters: {'platform': platform},
      );
      return ConnectionCheckResponse.fromJson(response.data);
    } on DioException catch (e) {
      if (e.response?.data != null) {
        return ConnectionCheckResponse.fromJson(e.response!.data);
      }
      rethrow;
    }
  }

  /// Generate AI content for instant post
  /// Supports optional image upload via multipart form data
  Future<GenerateContentResponse> generateContent({
    required String prompt,
    String platform = 'facebook',
    File? imageFile,
  }) async {
    // If no image, use simple JSON request
    if (imageFile == null) {
      final response = await _dio.post(
        '/brands/current/instant-post/generate',
        data: {
          'prompt': prompt,
          'platform': platform,
        },
      );
      return GenerateContentResponse.fromJson(response.data);
    }

    // With image, use multipart form data
    final formData = FormData.fromMap({
      'prompt': prompt,
      'platform': platform,
      'image': await MultipartFile.fromFile(
        imageFile.path,
        filename: 'instant_post_image.${imageFile.path.split('.').last}',
      ),
    });

    final response = await _dio.post(
      '/brands/current/instant-post/generate',
      data: formData,
      options: Options(
        contentType: 'multipart/form-data',
      ),
    );
    return GenerateContentResponse.fromJson(response.data);
  }

  /// Get a session by ID
  Future<InstantPostSession> getSession(String sessionId) async {
    final response = await _dio.get('/instant-post/$sessionId');
    return InstantPostSession.fromJson(response.data);
  }

  /// Update text in a session
  Future<void> updateText(String sessionId, String text) async {
    await _dio.patch(
      '/instant-post/$sessionId/text',
      data: {'text': text},
    );
  }

  /// Regenerate text content
  Future<GenerateContentResponse> regenerateText(String sessionId) async {
    final response = await _dio.post('/instant-post/$sessionId/regenerate-text');
    return GenerateContentResponse.fromJson(response.data);
  }

  /// Regenerate image
  Future<GenerateContentResponse> regenerateImage(String sessionId) async {
    final response = await _dio.post('/instant-post/$sessionId/regenerate-image');
    return GenerateContentResponse.fromJson(response.data);
  }

  /// Publish the instant post to social media
  Future<PublishResponse> publish({
    required String sessionId,
    required String socialConnectionId,
    String? finalText,
  }) async {
    final response = await _dio.post(
      '/instant-post/$sessionId/publish',
      data: {
        'social_connection_id': socialConnectionId,
        if (finalText != null) 'final_text': finalText,
      },
    );
    return PublishResponse.fromJson(response.data);
  }

  /// Get instant post history for current brand
  Future<List<InstantPostSession>> getHistory({int limit = 20}) async {
    final response = await _dio.get(
      '/brands/current/instant-posts',
      queryParameters: {'limit': limit},
    );

    final data = response.data['data'] as List? ?? [];
    return data.map((json) => InstantPostSession.fromJson(json)).toList();
  }
}

