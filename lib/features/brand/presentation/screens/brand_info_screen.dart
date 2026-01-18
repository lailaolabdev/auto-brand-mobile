import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/storage/secure_storage.dart';
import '../../../../shared/widgets/app_dialog.dart';
import 'package:dio/dio.dart';

/// Industry model for dropdown
class IndustryOption {
  final String id;
  final String emoji;
  final String name;

  IndustryOption({required this.id, required this.emoji, required this.name});

  factory IndustryOption.fromJson(Map<String, dynamic> json) {
    return IndustryOption(
      id: json['id'] as String,
      emoji: json['emoji'] as String? ?? '📦',
      name: json['name'] as String,
    );
  }
}

/// BrandTone model for dropdown
class ToneOption {
  final String id;
  final String emoji;
  final String name;

  ToneOption({required this.id, required this.emoji, required this.name});

  factory ToneOption.fromJson(Map<String, dynamic> json) {
    return ToneOption(
      id: json['id'] as String,
      emoji: json['emoji'] as String? ?? '😊',
      name: json['name'] as String,
    );
  }
}

class BrandInfoScreen extends StatefulWidget {
  const BrandInfoScreen({super.key});

  @override
  State<BrandInfoScreen> createState() => _BrandInfoScreenState();
}

class _BrandInfoScreenState extends State<BrandInfoScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();

  // Industry and Tone from database
  List<IndustryOption> _industries = [];
  List<ToneOption> _tones = [];
  String? _selectedIndustryId;
  String? _selectedToneId;
  
  bool _isLoading = false;
  bool _isLoadingOptions = true;

  @override
  void initState() {
    super.initState();
    _loadOptions();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _loadOptions() async {
    try {
      final dio = DioClient().dio;
      final response = await dio.get('/content-plans/discovery/options');

      if (mounted) {
        // Parse industries
        final industriesList = (response.data['industries'] as List<dynamic>?)
            ?.map((e) => IndustryOption.fromJson(e as Map<String, dynamic>))
            .toList() ?? [];
        
        // Parse tones
        final tonesList = (response.data['brand_tones'] as List<dynamic>?)
            ?.map((e) => ToneOption.fromJson(e as Map<String, dynamic>))
            .toList() ?? [];
        
        setState(() {
          _industries = industriesList;
          _tones = tonesList;
          _isLoadingOptions = false;
        });
      }
    } on DioException catch (e) {
      print('ERROR - Loading options: $e');
      if (mounted) {
        setState(() => _isLoadingOptions = false);
        // Continue with empty lists, user can still create brand
      }
    }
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
          'description': _descriptionController.text.trim(),
          'industry': _selectedIndustryId ?? '',
          'tone': _selectedToneId ?? '',
        },
      );

      // ====== DETAILED DEBUG LOGGING (for developers) ======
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
            data['brand']?['id']?.toString() ?? // Nested under 'brand' key
            data['data']?['id']?.toString() ??
            data['data']?['brand_id']?.toString();

        print('Extracted Brand ID: $brandId');
      } else if (response.data is String) {
        brandId = response.data;
      }

      if (brandId == null || brandId.isEmpty) {
        // Show user-friendly error (no technical details)
        if (mounted) {
          await AppDialog.showError(
            context: context,
            title: 'Unable to Create Brand',
            message:
                'We couldn\'t complete your brand setup. Please try again or contact support if the problem persists.',
          );
        }
        // Technical details only in console for developers
        print('ERROR: Brand ID not found in response structure');
        throw Exception('Brand ID not found in backend response');
      }

      // Save brand ID
      final storage = SecureStorage();
      await storage.saveCurrentBrandId(brandId);

      // Navigate to next screen (skip snackbar since we're navigating immediately)
      if (mounted) {
        context.go('/onboarding/upload-assets?brandId=$brandId');
      }
    } on DioException catch (e) {
      // Handle Dio-specific errors (network, server, etc.)
      String errorTitle = 'Unable to Create Brand';
      String errorMessage = 'Something went wrong. Please try again.';

      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout) {
        errorTitle = 'Connection Timeout';
        errorMessage =
            'The request took too long. Please check your internet connection and try again.';
      } else if (e.type == DioExceptionType.connectionError) {
        errorTitle = 'No Internet Connection';
        errorMessage = 'Please check your internet connection and try again.';
      } else if (e.response != null) {
        final statusCode = e.response?.statusCode;

        // Extract user-friendly message from server if available
        final serverMessage = e.response?.data?['error']?.toString() ??
            e.response?.data?['message']?.toString();

        if (statusCode == 400) {
          errorTitle = 'Invalid Information';
          errorMessage =
              serverMessage ?? 'Please check your information and try again.';
        } else if (statusCode == 401) {
          errorTitle = 'Session Expired';
          errorMessage = 'Please log in again.';
        } else if (statusCode == 500) {
          errorTitle = 'Server Error';
          errorMessage =
              'Our servers are having issues. Please try again later.';
        } else {
          errorMessage =
              serverMessage ?? 'Something went wrong. Please try again.';
        }
      }

      // Log technical details for developers (not shown to user)
      print('ERROR - Brand Creation Failed:');
      print('Type: ${e.type}');
      print('Status: ${e.response?.statusCode}');
      print('Message: ${e.message}');
      print('Response: ${e.response?.data}');

      if (mounted) {
        await AppDialog.showError(
          context: context,
          title: errorTitle,
          message: errorMessage,
        );
      }
    } catch (e, stackTrace) {
      // Handle any other errors
      print('UNEXPECTED ERROR: $e');
      print('Stack Trace: $stackTrace');

      if (mounted) {
        await AppDialog.showError(
          context: context,
          title: 'Something Went Wrong',
          message:
              'An unexpected error occurred. Please try again or contact support.',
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
      body: _isLoadingOptions
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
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

                      // Brand Description
                      Text('Brand Description', style: AppTextStyles.caption),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _descriptionController,
                        decoration: const InputDecoration(
                          hintText: 'Tell us about your brand or yourself',
                        ),
                        maxLines: 3,
                        maxLength: 500,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Great for personal branding! Describe what you do, your expertise, or what makes you unique.',
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Industry Dropdown
                      Text('Industry', style: AppTextStyles.caption),
                      const SizedBox(height: 8),
                      _buildIndustryDropdown(),
                      const SizedBox(height: 24),

                      // Tone Dropdown
                      Text('Brand Tone', style: AppTextStyles.caption),
                      const SizedBox(height: 8),
                      _buildToneDropdown(),
                      const SizedBox(height: 8),
                      Text(
                        'The tone helps AI generate content that matches your brand voice.',
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.textSecondary,
                        ),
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

  /// Build Industry dropdown selector
  Widget _buildIndustryDropdown() {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(12),
      ),
      child: DropdownButtonHideUnderline(
        child: ButtonTheme(
          alignedDropdown: true,
          child: DropdownButton<String>(
            value: _selectedIndustryId,
            hint: Row(
              children: [
                Icon(Icons.category, color: AppColors.textSecondary, size: 20),
                const SizedBox(width: 12),
                Text(
                  'Select your industry',
                  style: AppTextStyles.body.copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
            isExpanded: true,
            borderRadius: BorderRadius.circular(12),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            icon: const Icon(Icons.expand_more),
            items: _industries.map((industry) {
              return DropdownMenuItem<String>(
                value: industry.id,
                child: Row(
                  children: [
                    Text(industry.emoji, style: const TextStyle(fontSize: 20)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        industry.name,
                        style: AppTextStyles.body,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
            onChanged: (value) => setState(() => _selectedIndustryId = value),
          ),
        ),
      ),
    );
  }

  /// Build Tone dropdown selector
  Widget _buildToneDropdown() {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(12),
      ),
      child: DropdownButtonHideUnderline(
        child: ButtonTheme(
          alignedDropdown: true,
          child: DropdownButton<String>(
            value: _selectedToneId,
            hint: Row(
              children: [
                Icon(Icons.record_voice_over, color: AppColors.textSecondary, size: 20),
                const SizedBox(width: 12),
                Text(
                  'Select your brand tone',
                  style: AppTextStyles.body.copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
            isExpanded: true,
            borderRadius: BorderRadius.circular(12),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            icon: const Icon(Icons.expand_more),
            items: _tones.map((tone) {
              return DropdownMenuItem<String>(
                value: tone.id,
                child: Row(
                  children: [
                    Text(tone.emoji, style: const TextStyle(fontSize: 20)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        tone.name,
                        style: AppTextStyles.body,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
            onChanged: (value) => setState(() => _selectedToneId = value),
          ),
        ),
      ),
    );
  }
}
