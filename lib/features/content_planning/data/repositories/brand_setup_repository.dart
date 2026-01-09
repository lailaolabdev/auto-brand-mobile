import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../models/brand_setup_model.dart';

/// Repository for checking brand setup status before content planning
class BrandSetupRepository {
  final Dio _dio = DioClient().dio;

  /// Get the current brand's setup status
  Future<BrandSetupStatus> getSetupStatus() async {
    try {
      final response = await _dio.get('/brands/current/setup-status');
      return BrandSetupStatus.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      print('ERROR - Getting brand setup status: $e');
      rethrow;
    }
  }

  /// Get products available for selection in content planning
  Future<List<ProductSummary>> getProductsForSelection() async {
    try {
      final response = await _dio.get('/brands/current/products/for-selection');
      final data = response.data as Map<String, dynamic>;
      final products = (data['products'] as List<dynamic>?)
              ?.map((e) => ProductSummary.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [];
      return products;
    } on DioException catch (e) {
      print('ERROR - Getting products for selection: $e');
      rethrow;
    }
  }
}

