import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/storage/secure_storage.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_snackbar.dart';
import 'package:dio/dio.dart';

class BrandInfoScreen extends StatefulWidget {
  const BrandInfoScreen({super.key});

  @override
  State<BrandInfoScreen> createState() => _BrandInfoScreenState();
}

class _BrandInfoScreenState extends State<BrandInfoScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();

  String _selectedIndustry = 'E-commerce';
  String _selectedTone = 'Friendly';
  bool _isLoading = false;

  final List<String> _industries = [
    'E-commerce',
    'Food & Beverage',
    'Fashion',
    'Technology',
    'Health & Wellness',
    'Education',
    'Real Estate',
    'Travel',
    'Other',
  ];

  final List<String> _tones = ['Professional', 'Friendly', 'Luxury', 'Playful'];

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _createBrand() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final dio = DioClient().dio;
      final response = await dio.post(
        '/brands',
        data: {
          'name': _nameController.text.trim(),
          'industry': _selectedIndustry,
          'tone': _selectedTone,
        },
      );

      // ====== DETAILED DEBUG LOGGING ======
      print('==================== API RESPONSE DEBUG ====================');
      print('Status Code: ${response.statusCode}');
      print('Response Data Type: ${response.data.runtimeType}');
      print('Response Data: ${response.data}');

      if (response.data is Map) {
        print('Response Keys: ${(response.data as Map).keys.toList()}');
        print('Full Response Map: ${response.data}');
      }
      print('===========================================================');

      // Handle different response structures
      String? brandId;
      if (response.data is Map) {
        final data = response.data as Map<String, dynamic>;

        // Try multiple possible locations for the brand ID
        brandId = data['id']?.toString() ??
            data['brand_id']?.toString() ??
            data['brandId']?.toString() ??
            data['_id']?.toString() ?? // MongoDB style
            data['data']?['id']?.toString() ??
            data['data']?['brand_id']?.toString();

        print('Extracted Brand ID: $brandId');
      } else if (response.data is String) {
        brandId = response.data;
      }

      if (brandId == null || brandId.isEmpty) {
        // Show detailed error dialog
        if (mounted) {
          await AppDialog.showError(
            context: context,
            title: 'Backend Response Error',
            message:
                'The server did not return a valid brand ID. This is likely a backend issue.\n\nResponse: ${response.data}\n\nPlease check your backend API.',
          );
        }
        throw Exception('Brand ID not found in backend response');
      }

      // Save brand ID
      final storage = SecureStorage();
      await storage.saveCurrentBrandId(brandId);

      // Show success feedback
      if (mounted) {
        AppSnackBar.showSuccess(
          context,
          'Brand created successfully!',
        );

        // Navigate to next screen
        context.go('/onboarding/upload-assets?brandId=$brandId');
      }
    } on DioException catch (e) {
      // Handle Dio-specific errors (network, server, etc.)
      String errorMessage = 'Failed to create brand';
      String errorDetails = '';

      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout) {
        errorMessage = 'Connection Timeout';
        errorDetails =
            'The request took too long. Please check your internet connection and try again.';
      } else if (e.type == DioExceptionType.connectionError) {
        errorMessage = 'No Internet Connection';
        errorDetails = 'Please check your internet connection and try again.';
      } else if (e.response != null) {
        errorMessage = 'Server Error (${e.response?.statusCode ?? "Unknown"})';
        errorDetails = e.response?.data?['message']?.toString() ??
            e.response?.data?['error']?.toString() ??
            e.message ??
            'The server encountered an error. Please try again later.';
      } else {
        errorDetails = e.message ?? 'An unexpected error occurred.';
      }

      print('DioException: $errorMessage - $errorDetails');

      if (mounted) {
        await AppDialog.showError(
          context: context,
          title: errorMessage,
          message: errorDetails,
        );
      }
    } catch (e, stackTrace) {
      // Handle any other errors
      print('Unexpected Error: $e');
      print('Stack Trace: $stackTrace');

      if (mounted) {
        await AppDialog.showError(
          context: context,
          title: 'Unexpected Error',
          message: e.toString(),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: const Text('Create Your Brand'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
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
                          color: AppColors.divider,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 32),

                Text('Tell us about your brand', style: AppTextStyles.h1),
                const SizedBox(height: 8),
                Text(
                  'We\'ll use this to generate personalized content',
                  style: AppTextStyles.body.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 32),

                // Brand Name
                Text('Brand Name *', style: AppTextStyles.caption),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    hintText: 'Enter your brand name',
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter a brand name';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 24),

                // Industry
                Text('Industry *', style: AppTextStyles.caption),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: _selectedIndustry,
                  decoration: const InputDecoration(
                    hintText: 'Select your industry',
                  ),
                  items: _industries.map((industry) {
                    return DropdownMenuItem(
                      value: industry,
                      child: Text(industry),
                    );
                  }).toList(),
                  onChanged: (value) {
                    setState(() => _selectedIndustry = value!);
                  },
                ),
                const SizedBox(height: 24),

                // Tone
                Text('Brand Tone *', style: AppTextStyles.caption),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _tones.map((tone) {
                    final isSelected = _selectedTone == tone;
                    return ChoiceChip(
                      label: Text(tone),
                      selected: isSelected,
                      onSelected: (selected) {
                        setState(() => _selectedTone = tone);
                      },
                      selectedColor: AppColors.primary,
                      labelStyle: AppTextStyles.body.copyWith(
                        color:
                            isSelected ? Colors.white : AppColors.textPrimary,
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 40),

                // Continue Button
                ElevatedButton(
                  onPressed: _isLoading ? null : _createBrand,
                  child: _isLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation(Colors.white),
                          ),
                        )
                      : const Text('Continue'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
