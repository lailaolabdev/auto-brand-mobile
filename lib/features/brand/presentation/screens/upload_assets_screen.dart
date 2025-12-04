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

  Future<void> _uploadLogo() async {
    if (_logoImage == null) {
      // No logo selected, skip to next step
      _goToNextStep();
      return;
    }

    setState(() => _isUploading = true);

    try {
      final dio = DioClient().dio;

      // Upload logo using NEW API: POST /brands/:id/logo
      final formData = dio_lib.FormData.fromMap({
        'file': await dio_lib.MultipartFile.fromFile(
          _logoImage!.path,
          filename: 'logo.jpg',
        ),
      });

      final response = await dio.post(
        '/brands/${widget.brandId}/logo',
        data: formData,
      );

      // Response: { "message": "...", "logo_url": "...", "brand": {...} }
      if (response.data != null) {
        print('Logo uploaded: ${response.data['logo_url']}');
      }

      if (mounted) {
        AppSnackBar.showSuccess(context, 'Logo uploaded successfully!');
        _goToNextStep();
      }
    } catch (e) {
      // Log technical details
      print('ERROR - Logo Upload Failed: $e');
      _showError('Unable to upload logo. Please try again.');
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  void _goToNextStep() {
    // Redirect to AI Content Planning Wizard
    context.go('/content-planning/intro');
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
        title: const Text('Upload Logo'),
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

              Text('Upload Your Brand Logo', style: AppTextStyles.h1),
              const SizedBox(height: 8),
              Text(
                'Add your logo so AI can use it in your content',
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
                  height: 200,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _logoImage != null
                          ? AppColors.primary
                          : AppColors.divider,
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
                              size: 64,
                              color: AppColors.textSecondary,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Tap to upload logo',
                              style: AppTextStyles.body.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'PNG, JPG up to 5MB',
                              style: AppTextStyles.small.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        )
                      : Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.file(
                                File(_logoImage!.path),
                                width: double.infinity,
                                height: double.infinity,
                                fit: BoxFit.contain,
                              ),
                            ),
                            Positioned(
                              top: 8,
                              right: 8,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  shape: BoxShape.circle,
                                ),
                                child: IconButton(
                                  icon: const Icon(Icons.close,
                                      color: Colors.white, size: 20),
                                  onPressed: () {
                                    setState(() => _logoImage = null);
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 24),

              // Info card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(Icons.lightbulb_outline, color: AppColors.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'You can add product photos later when creating products in the Products section.',
                        style: AppTextStyles.small.copyWith(
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 40),

              // Continue Button
              ElevatedButton(
                onPressed: _isUploading ? null : _uploadLogo,
                child: _isUploading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation(Colors.white),
                        ),
                      )
                    : Text(_logoImage != null
                        ? 'Upload & Continue'
                        : 'Continue Without Logo'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
