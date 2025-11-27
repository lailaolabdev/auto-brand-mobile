import 'dart:io';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../shared/widgets/app_snackbar.dart';
import 'package:dio/dio.dart' as dio_lib;

class UploadAssetsScreen extends StatefulWidget {
  final String brandId;

  const UploadAssetsScreen({super.key, required this.brandId});

  @override
  State<UploadAssetsScreen> createState() => _UploadAssetsScreenState();
}

class _UploadAssetsScreenState extends State<UploadAssetsScreen> {
  final ImagePicker _picker = ImagePicker();
  XFile? _logoImage;
  final List<XFile> _productImages = [];
  bool _isUploading = false;

  Future<void> _pickLogo() async {
    try {
      final image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (image != null) {
        setState(() => _logoImage = image);
      }
    } catch (e) {
      _showError('Error picking image: $e');
    }
  }

  Future<void> _pickProducts() async {
    try {
      final images = await _picker.pickMultiImage(
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (images.isNotEmpty) {
        setState(() {
          _productImages.clear();
          _productImages.addAll(images);
        });
      }
    } catch (e) {
      _showError('Error picking images: $e');
    }
  }

  Future<void> _uploadAssets() async {
    if (_logoImage == null && _productImages.isEmpty) {
      _showError('Please select at least one image');
      return;
    }

    setState(() => _isUploading = true);

    try {
      final dio = DioClient().dio;
      int uploadedCount = 0;

      // Upload logo
      if (_logoImage != null) {
        final formData = dio_lib.FormData.fromMap({
          'type': 'logo',
          'file': await dio_lib.MultipartFile.fromFile(
            _logoImage!.path,
            filename: 'logo.jpg',
          ),
        });

        final response = await dio.post(
          '/brands/${widget.brandId}/assets',
          data: formData,
        );

        // API returns: { "id": "...", "url": "...", "type": "logo" }
        if (response.data != null) {
          uploadedCount++;
          print('Logo uploaded: ${response.data['url']}');
        }
      }

      // Upload products
      for (final product in _productImages) {
        final formData = dio_lib.FormData.fromMap({
          'type': 'product',
          'file': await dio_lib.MultipartFile.fromFile(
            product.path,
            filename: 'product_${DateTime.now().millisecondsSinceEpoch}.jpg',
          ),
        });

        final response = await dio.post(
          '/brands/${widget.brandId}/assets',
          data: formData,
        );

        if (response.data != null) {
          uploadedCount++;
          print('Product uploaded: ${response.data['url']}');
        }
      }

      if (mounted) {
        AppSnackBar.showSuccess(
          context,
          '$uploadedCount asset(s) uploaded successfully',
        );
        // Redirect to AI Content Planning Wizard
        context.go('/content-planning/intro');
      }
    } catch (e) {
      // Log technical details
      print('ERROR - Asset Upload Failed: $e');

      _showError('Unable to upload assets. Please try again.');
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  void _skip() {
    context.go('/home');
  }

  void _showError(String message) {
    AppSnackBar.showError(context, message);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: const Text('Upload Assets'),
        actions: [
          TextButton(
            onPressed: _isUploading ? null : _skip,
            child: const Text('Skip'),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Progress indicator
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 32),

              Text('Upload Your Brand Assets', style: AppTextStyles.h1),
              const SizedBox(height: 8),
              Text(
                'Add your logo and product photos for AI to use',
                style: AppTextStyles.body.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 32),

              // Logo Section
              Text('Logo', style: AppTextStyles.h3),
              const SizedBox(height: 12),
              GestureDetector(
                onTap: _pickLogo,
                child: Container(
                  height: 150,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.divider,
                      width: 2,
                      style: BorderStyle.solid,
                    ),
                  ),
                  child: _logoImage == null
                      ? Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.add_photo_alternate,
                              size: 48,
                              color: AppColors.textSecondary,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Tap to upload logo',
                              style: AppTextStyles.body.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        )
                      : ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.file(
                            File(_logoImage!.path),
                            fit: BoxFit.cover,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 32),

              // Products Section
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Product Photos', style: AppTextStyles.h3),
                  TextButton.icon(
                    onPressed: _pickProducts,
                    icon: const Icon(Icons.add),
                    label: const Text('Add'),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              if (_productImages.isEmpty)
                Container(
                  height: 150,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.divider,
                      width: 2,
                      style: BorderStyle.solid,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.image,
                        size: 48,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'No products added yet',
                        style: AppTextStyles.body.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                )
              else
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                  ),
                  itemCount: _productImages.length,
                  itemBuilder: (context, index) {
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.file(
                        File(_productImages[index].path),
                        fit: BoxFit.cover,
                      ),
                    );
                  },
                ),
              const SizedBox(height: 40),

              // Upload Button
              ElevatedButton(
                onPressed: _isUploading ? null : _uploadAssets,
                child: _isUploading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation(Colors.white),
                        ),
                      )
                    : const Text('Complete Setup'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
