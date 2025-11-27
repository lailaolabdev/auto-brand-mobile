import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../shared/widgets/app_snackbar.dart';
import 'package:dio/dio.dart' as dio_lib;

class AssetsScreen extends StatefulWidget {
  const AssetsScreen({super.key});

  @override
  State<AssetsScreen> createState() => _AssetsScreenState();
}

class _AssetsScreenState extends State<AssetsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final ImagePicker _picker = ImagePicker();

  bool _isLoading = false;
  List<Map<String, dynamic>> _logoAssets = [];
  List<Map<String, dynamic>> _productAssets = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadAssets();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAssets() async {
    setState(() => _isLoading = true);

    try {
      final dio = DioClient().dio;
      final response = await dio.get('/brands/current/assets');

      // API returns { "data": [...], "count": N }
      final assets = response.data['data'] as List? ?? [];

      setState(() {
        _logoAssets = assets
            .where((a) => a['type'] == 'logo')
            .map((e) => e as Map<String, dynamic>)
            .toList();
        _productAssets = assets
            .where((a) => a['type'] == 'product')
            .map((e) => e as Map<String, dynamic>)
            .toList();
      });
    } catch (e) {
      // Log technical details
      print('ERROR - Loading Assets Failed: $e');

      if (mounted) {
        AppSnackBar.showError(
          context,
          'Unable to load assets. Please try again.',
        );
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _uploadAsset(String type) async {
    try {
      final image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );

      if (image == null) return;

      setState(() => _isLoading = true);

      final dio = DioClient().dio;
      final formData = dio_lib.FormData.fromMap({
        'type': type,
        'file': await dio_lib.MultipartFile.fromFile(
          image.path,
          filename: '${type}_${DateTime.now().millisecondsSinceEpoch}.jpg',
        ),
      });

      await dio.post('/brands/current/assets', data: formData);
      await _loadAssets();

      if (mounted) {
        AppSnackBar.showSuccess(
          context,
          'Asset uploaded successfully',
        );
      }
    } catch (e) {
      // Log technical details
      print('ERROR - Asset Upload Failed: $e');

      if (mounted) {
        AppSnackBar.showError(
          context,
          'Unable to upload asset. Please try again.',
        );
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteAsset(String assetId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Asset'),
        content: const Text('Are you sure you want to delete this asset?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final dio = DioClient().dio;
      await dio.delete('/brands/current/assets/$assetId');
      await _loadAssets();

      if (mounted) {
        AppSnackBar.showSuccess(
          context,
          'Asset deleted successfully',
        );
      }
    } catch (e) {
      // Log technical details
      print('ERROR - Asset Delete Failed: $e');

      if (mounted) {
        AppSnackBar.showError(
          context,
          'Unable to delete asset. Please try again.',
        );
      }
    }
  }

  Widget _buildAssetGrid(List<Map<String, dynamic>> assets, String type) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (assets.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.image, size: 64, color: AppColors.textSecondary),
            const SizedBox(height: 16),
            Text(
              'No ${type}s yet',
              style: AppTextStyles.body.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              onPressed: () => _uploadAsset(type),
              icon: const Icon(Icons.add),
              label: Text('Add ${type.capitalize()}'),
            ),
          ],
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: assets.length,
      itemBuilder: (context, index) {
        final asset = assets[index];
        return GestureDetector(
          onLongPress: () => _deleteAsset(asset['id']),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: CachedNetworkImage(
              imageUrl: asset['url'],
              fit: BoxFit.cover,
              placeholder: (context, url) => Container(
                color: AppColors.surface,
                child: const Center(child: CircularProgressIndicator()),
              ),
              errorWidget: (context, url, error) => Container(
                color: AppColors.surface,
                child: Icon(Icons.error, color: AppColors.error),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: const Text('Brand Assets'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [Tab(text: 'Logo'), Tab(text: 'Products')],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildAssetGrid(_logoAssets, 'logo'),
          _buildAssetGrid(_productAssets, 'product'),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          final type = _tabController.index == 0 ? 'logo' : 'product';
          _uploadAsset(type);
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}

extension StringExtension on String {
  String capitalize() {
    return "${this[0].toUpperCase()}${substring(1)}";
  }
}
