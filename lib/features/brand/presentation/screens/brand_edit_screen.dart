import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:dio/dio.dart';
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
  late TextEditingController _industryController;
  late TextEditingController _toneController;
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _industryController = TextEditingController();
    _toneController = TextEditingController();
    _loadBrandData();
  }

  @override
  void dispose() {
    _nameController.dispose();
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
          _industryController.text = response.data['industry'] ?? '';
          _toneController.text = response.data['tone'] ?? '';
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

  Future<void> _saveBrand() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      final dio = DioClient().dio;
      await dio.put('/brands/${widget.brandId}', data: {
        'name': _nameController.text.trim(),
        'industry': _industryController.text.trim(),
        'tone': _toneController.text.trim(),
      });

      if (mounted) {
        AppSnackBar.showSuccess(context, 'Brand updated successfully!');
        context.pop();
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
                    // Brand Avatar
                    Center(
                      child: CircleAvatar(
                        radius: 50,
                        backgroundColor: AppColors.primary,
                        child: Text(
                          _nameController.text.isNotEmpty
                              ? _nameController.text[0].toUpperCase()
                              : 'B',
                          style: AppTextStyles.h1.copyWith(
                            color: Colors.white,
                            fontSize: 36,
                          ),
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
