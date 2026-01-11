import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/network/dio_client.dart';
import '../models/host_image_model.dart';

class HostImageRepository {
  final Dio _dio = DioClient().dio;

  /// Upload a new host/presenter image
  Future<HostImage> uploadHostImage({
    required String brandId,
    required XFile imageFile,
    String? name,
    String imageType = 'presenter',
    String? description,
    String? gender,
    String ageRange = 'adult',
    bool isDefault = false,
  }) async {
    try {
      final formData = FormData.fromMap({
        'image': await MultipartFile.fromFile(
          imageFile.path,
          filename: imageFile.name,
        ),
        'name': name ?? '',
        'image_type': imageType,
        'description': description ?? '',
        'gender': gender ?? '',
        'age_range': ageRange,
        'is_default': isDefault.toString(),
      });

      final response = await _dio.post(
        '/brands/$brandId/host-images',
        data: formData,
      );

      return HostImage.fromJson(response.data['host_image']);
    } on DioException catch (e) {
      throw Exception(e.response?.data?['error'] ?? 'Failed to upload host image');
    }
  }

  /// List all host images for a brand
  Future<List<HostImage>> listHostImages(String brandId) async {
    try {
      final response = await _dio.get('/brands/$brandId/host-images');
      final data = response.data['host_images'] as List? ?? [];
      return data.map((json) => HostImage.fromJson(json)).toList();
    } on DioException catch (e) {
      throw Exception(e.response?.data?['error'] ?? 'Failed to fetch host images');
    }
  }

  /// Set a host image as default
  Future<HostImage> setDefaultHostImage(String brandId, String imageId) async {
    try {
      final response = await _dio.patch(
        '/brands/$brandId/host-images/$imageId/default',
      );
      return HostImage.fromJson(response.data['host_image']);
    } on DioException catch (e) {
      throw Exception(e.response?.data?['error'] ?? 'Failed to set default host image');
    }
  }

  /// Delete a host image
  Future<void> deleteHostImage(String brandId, String imageId) async {
    try {
      await _dio.delete('/brands/$brandId/host-images/$imageId');
    } on DioException catch (e) {
      throw Exception(e.response?.data?['error'] ?? 'Failed to delete host image');
    }
  }

  /// Get template categories for content planning
  Future<List<TemplateCategory>> getTemplateCategories() async {
    try {
      final response = await _dio.get('/brands/template-categories');
      final data = response.data['categories'] as List? ?? [];
      return data.map((json) => TemplateCategory.fromJson(json)).toList();
    } on DioException catch (e) {
      throw Exception(e.response?.data?['error'] ?? 'Failed to fetch categories');
    }
  }
}

