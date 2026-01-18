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
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isUploadingLogo = false;
  String? _logoUrl;
  File? _selectedLogo;
  
  // Industry and Tone dropdowns
  List<IndustryOption> _industries = [];
  List<ToneOption> _tones = [];
  String? _selectedIndustryId;
  String? _selectedToneId;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _descriptionController = TextEditingController();
    _loadData();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    try {
      final dio = DioClient().dio;
      
      // Load brand data and discovery options (industries, tones) in parallel
      final results = await Future.wait([
        dio.get('/brands/${widget.brandId}'),
        dio.get('/content-plans/discovery/options'),
      ]);
      
      final brandResponse = results[0];
      final optionsResponse = results[1];

      if (mounted) {
        // Parse industries
        final industriesList = (optionsResponse.data['industries'] as List<dynamic>?)
            ?.map((e) => IndustryOption.fromJson(e as Map<String, dynamic>))
            .toList() ?? [];
        
        // Parse tones
        final tonesList = (optionsResponse.data['brand_tones'] as List<dynamic>?)
            ?.map((e) => ToneOption.fromJson(e as Map<String, dynamic>))
            .toList() ?? [];
        
        setState(() {
          _industries = industriesList;
          _tones = tonesList;
          
          // Load brand data
          _nameController.text = brandResponse.data['name'] ?? '';
          _descriptionController.text = brandResponse.data['description'] ?? '';
          _logoUrl = brandResponse.data['logo_url'];
          
          // Match industry by ID or name
          final brandIndustry = brandResponse.data['industry'] as String? ?? '';
          _selectedIndustryId = _findIndustryId(brandIndustry);
          
          // Match tone by ID or name
          final brandTone = brandResponse.data['tone'] as String? ?? '';
          _selectedToneId = _findToneId(brandTone);
          
          _isLoading = false;
        });
      }
    } on DioException catch (e) {
      print('ERROR - Loading data: $e');
      if (mounted) {
        AppSnackBar.showError(
          context,
          e.response?.data['error'] ?? 'Failed to load data',
        );
        setState(() => _isLoading = false);
      }
    }
  }
  
  /// Find industry ID by matching ID or name
  String? _findIndustryId(String value) {
    if (value.isEmpty) return null;
    
    // Try exact ID match first
    final byId = _industries.where((i) => i.id == value).firstOrNull;
    if (byId != null) return byId.id;
    
    // Try name match (case insensitive)
    final byName = _industries.where(
      (i) => i.name.toLowerCase() == value.toLowerCase()
    ).firstOrNull;
    if (byName != null) return byName.id;
    
    // Try partial match
    final byPartial = _industries.where(
      (i) => i.name.toLowerCase().contains(value.toLowerCase()) ||
             value.toLowerCase().contains(i.name.toLowerCase())
    ).firstOrNull;
    return byPartial?.id;
  }
  
  /// Find tone ID by matching ID or name
  String? _findToneId(String value) {
    if (value.isEmpty) return null;
    
    // Try exact ID match first
    final byId = _tones.where((t) => t.id == value).firstOrNull;
    if (byId != null) return byId.id;
    
    // Try name match (case insensitive)
    final byName = _tones.where(
      (t) => t.name.toLowerCase() == value.toLowerCase()
    ).firstOrNull;
    if (byName != null) return byName.id;
    
    // Try partial match
    final byPartial = _tones.where(
      (t) => t.name.toLowerCase().contains(value.toLowerCase()) ||
             value.toLowerCase().contains(t.name.toLowerCase())
    ).firstOrNull;
    return byPartial?.id;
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
        'industry': _selectedIndustryId ?? '',
        'tone': _selectedToneId ?? '',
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

                    // Industry Dropdown
                    Text('Industry', style: AppTextStyles.bodyMedium),
                    const SizedBox(height: 8),
                    _buildIndustryDropdown(),
                    const SizedBox(height: 24),

                    // Tone Dropdown
                    Text('Brand Tone', style: AppTextStyles.bodyMedium),
                    const SizedBox(height: 8),
                    _buildToneDropdown(),
                    const SizedBox(height: 8),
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
