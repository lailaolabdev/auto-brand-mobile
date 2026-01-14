import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'dart:io';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../shared/widgets/app_snackbar.dart';

class BrandEditScreen extends StatefulWidget {
  final String brandId;

  const BrandEditScreen({super.key, required this.brandId});

  @override
  State<BrandEditScreen> createState() => _BrandEditScreenState();
}

class _BrandEditScreenState extends State<BrandEditScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _descriptionController;
  late TextEditingController _industryController;
  late TextEditingController _toneController;
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isUploadingLogo = false;
  String? _logoUrl;
  File? _selectedLogo;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _descriptionController = TextEditingController();
    _industryController = TextEditingController();
    _toneController = TextEditingController();
    _loadBrandData();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _industryController.dispose();
    _toneController.dispose();
    super.dispose();
  }

  Future<void> _loadBrandData() async {
    try {
      final dio = DioClient().dio;
      final response = await dio.get('/brands/${widget.brandId}');

      if (response.data != null) {
        setState(() {
          _nameController.text = response.data['name'] ?? '';
          _descriptionController.text = response.data['description'] ?? '';
          _industryController.text = response.data['industry'] ?? '';
          _toneController.text = response.data['tone'] ?? '';
          _logoUrl = response.data['logo_url'];
          _isLoading = false;
        });
      }
    } on DioException catch (e) {
      print('ERROR - Loading brand: $e');
      if (mounted) {
        AppSnackBar.showError(
          context,
          e.response?.data['error'] ?? 'Failed to load brand',
        );
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _pickLogo() async {
    final picker = ImagePicker();
    final image = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 85,
    );

    if (image != null) {
      setState(() {
        _selectedLogo = File(image.path);
      });
      // Auto-upload when selected
      await _uploadLogo();
    }
  }

  Future<void> _uploadLogo() async {
    if (_selectedLogo == null) return;

    setState(() => _isUploadingLogo = true);

    try {
      final dio = DioClient().dio;
      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(
          _selectedLogo!.path,
          filename: 'logo.jpg',
        ),
      });

      // NEW API: POST /brands/:id/logo
      final response = await dio.post(
        '/brands/${widget.brandId}/logo',
        data: formData,
      );

      // Response: { "message": "...", "logo_url": "...", "brand": {...} }
      if (response.data != null && mounted) {
        setState(() {
          _logoUrl =
              response.data['logo_url'] ?? response.data['brand']?['logo_url'];
          _selectedLogo = null;
        });
        AppSnackBar.showSuccess(context, 'Logo uploaded successfully!');
      }
    } on DioException catch (e) {
      print('ERROR - Uploading logo: $e');
      if (mounted) {
        AppSnackBar.showError(context, 'Failed to upload logo');
        setState(() => _selectedLogo = null);
      }
    } finally {
      if (mounted) {
        setState(() => _isUploadingLogo = false);
      }
    }
  }

  Future<void> _saveBrand() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      final dio = DioClient().dio;
      await dio.put('/brands/${widget.brandId}', data: {
        'name': _nameController.text.trim(),
        'description': _descriptionController.text.trim(),
        'industry': _industryController.text.trim(),
        'tone': _toneController.text.trim(),
        if (_logoUrl != null) 'logo_url': _logoUrl,
      });

      if (mounted) {
        AppSnackBar.showSuccess(context, 'Brand updated successfully!');
        context.pop(true); // Return true to indicate successful save
      }
    } on DioException catch (e) {
      print('ERROR - Updating brand: $e');
      if (mounted) {
        AppSnackBar.showError(
          context,
          e.response?.data['error'] ?? 'Failed to update brand',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: const Text('Edit Brand Profile'),
        actions: [
          if (!_isLoading)
            TextButton(
              onPressed: _isSaving ? null : _saveBrand,
              child: _isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(
                      'Save',
                      style: TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Brand Logo - Tappable to change
                    Center(
                      child: GestureDetector(
                        onTap: _isUploadingLogo ? null : _pickLogo,
                        child: Stack(
                          children: [
                            // Logo/Avatar
                            Container(
                              width: 120,
                              height: 120,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.primary,
                                image: _selectedLogo != null
                                    ? DecorationImage(
                                        image: FileImage(_selectedLogo!),
                                        fit: BoxFit.cover,
                                      )
                                    : (_logoUrl != null && _logoUrl!.isNotEmpty)
                                        ? DecorationImage(
                                            image: CachedNetworkImageProvider(
                                                _logoUrl!),
                                            fit: BoxFit.cover,
                                          )
                                        : null,
                              ),
                              child: (_selectedLogo == null && _logoUrl == null)
                                  ? Center(
                                      child: Text(
                                        _nameController.text.isNotEmpty
                                            ? _nameController.text[0]
                                                .toUpperCase()
                                            : 'B',
                                        style: AppTextStyles.h1.copyWith(
                                          color: Colors.white,
                                          fontSize: 48,
                                        ),
                                      ),
                                    )
                                  : null,
                            ),
                            // Edit overlay
                            Positioned(
                              bottom: 0,
                              right: 0,
                              child: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 2,
                                  ),
                                ),
                                child: _isUploadingLogo
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.camera_alt,
                                        color: Colors.white,
                                        size: 16,
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: Text(
                        'Tap to change logo',
                        style: AppTextStyles.small.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),

                    // Brand Name
                    Text('Brand Name', style: AppTextStyles.bodyMedium),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _nameController,
                      decoration: InputDecoration(
                        hintText: 'Enter brand name',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        prefixIcon: const Icon(Icons.business),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Brand name is required';
                        }
                        return null;
                      },
                      onChanged: (value) => setState(() {}),
                    ),
                    const SizedBox(height: 24),

                    // Brand Description
                    Text('Brand Description', style: AppTextStyles.bodyMedium),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _descriptionController,
                      decoration: InputDecoration(
                        hintText: 'Tell us about your brand or yourself',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        prefixIcon: const Icon(Icons.description),
                        alignLabelWithHint: true,
                      ),
                      maxLines: 3,
                      maxLength: 500,
                    ),
                    Text(
                      'Great for personal branding! Describe what you do, your expertise, or what makes you unique.',
                      style: AppTextStyles.small.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Industry
                    Text('Industry', style: AppTextStyles.bodyMedium),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _industryController,
                      decoration: InputDecoration(
                        hintText: 'e.g., Food & Beverage, Technology',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        prefixIcon: const Icon(Icons.category),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Tone
                    Text('Brand Tone', style: AppTextStyles.bodyMedium),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _toneController,
                      decoration: InputDecoration(
                        hintText: 'e.g., Friendly, Professional',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        prefixIcon: const Icon(Icons.record_voice_over),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'The tone helps AI generate content that matches your brand voice.',
                      style: AppTextStyles.small.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 32),

                    // Save Button
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _isSaving ? null : _saveBrand,
                        child: _isSaving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Save Changes'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
