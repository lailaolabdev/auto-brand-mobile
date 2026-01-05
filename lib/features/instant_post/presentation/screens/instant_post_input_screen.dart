import 'dart:io';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../shared/widgets/app_snackbar.dart';
import '../../data/repositories/instant_post_repository.dart';
import '../../data/models/instant_post_model.dart';

/// Screen for entering instant post prompt
class InstantPostInputScreen extends StatefulWidget {
  const InstantPostInputScreen({super.key});

  @override
  State<InstantPostInputScreen> createState() => _InstantPostInputScreenState();
}

class _InstantPostInputScreenState extends State<InstantPostInputScreen> {
  final _repository = InstantPostRepository();
  final _promptController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  final _imagePicker = ImagePicker();

  bool _isLoading = false;
  bool _isCheckingConnection = true;
  ConnectionCheckResponse? _connectionStatus;
  String _selectedPlatform = 'facebook';
  File? _selectedImage;

  @override
  void initState() {
    super.initState();
    _checkConnection();
  }

  @override
  void dispose() {
    _promptController.dispose();
    super.dispose();
  }

  Future<void> _checkConnection() async {
    setState(() => _isCheckingConnection = true);
    try {
      final status = await _repository.checkSocialConnection(
        platform: _selectedPlatform,
      );
      setState(() => _connectionStatus = status);
    } catch (e) {
      print('Error checking connection: $e');
      setState(() {
        _connectionStatus = ConnectionCheckResponse(
          connected: false,
          platform: _selectedPlatform,
          requiresConnect: true,
          message: 'Failed to check connection status',
        );
      });
    } finally {
      setState(() => _isCheckingConnection = false);
    }
  }

  Future<void> _pickImage() async {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Take a Photo'),
              onTap: () {
                Navigator.pop(context);
                _getImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Choose from Gallery'),
              onTap: () {
                Navigator.pop(context);
                _getImage(ImageSource.gallery);
              },
            ),
            if (_selectedImage != null)
              ListTile(
                leading: const Icon(Icons.delete, color: Colors.red),
                title: const Text('Remove Image', style: TextStyle(color: Colors.red)),
                onTap: () {
                  Navigator.pop(context);
                  setState(() => _selectedImage = null);
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _getImage(ImageSource source) async {
    try {
      final pickedFile = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 85,
      );
      if (pickedFile != null) {
        setState(() {
          _selectedImage = File(pickedFile.path);
        });
      }
    } catch (e) {
      print('Error picking image: $e');
      if (mounted) {
        AppSnackBar.showError(context, 'Failed to pick image');
      }
    }
  }

  Future<void> _generateContent() async {
    if (!_formKey.currentState!.validate()) return;

    if (_connectionStatus?.connected != true) {
      _showConnectDialog();
      return;
    }

    setState(() => _isLoading = true);

    try {
      final response = await _repository.generateContent(
        prompt: _promptController.text.trim(),
        platform: _selectedPlatform,
        imageFile: _selectedImage, // Include selected image
      );

      if (mounted) {
        // Navigate to preview screen with generated content
        context.push(
          '/instant-post/preview',
          extra: {
            'sessionId': response.sessionId,
            'generatedText': response.generatedText,
            'generatedHashtags': response.generatedHashtags,
            'imageUrl': response.imageUrl,
            'imageDescription': response.imageDescription,
            'connectionId': _connectionStatus?.connectionId,
            'pageName': _connectionStatus?.pageName,
          },
        );
      }
    } on DioException catch (e) {
      print('Error generating content: $e');
      if (mounted) {
        final errorData = e.response?.data;
        final errorMessage = errorData?['error'] ?? 'Failed to generate content';

        // Check if requires connection
        if (errorData?['requires_connect'] == true) {
          _showConnectDialog();
        } else {
          // Show error dialog for better visibility
          _showErrorDialog(errorMessage, e.response?.statusCode ?? 500);
        }
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showConnectDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Connect Facebook Page'),
        content: const Text(
          'To use Instant Post, you need to connect your Facebook Page first.\n\n'
          'Would you like to connect now?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Later'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              context.push('/connect-accounts');
            },
            child: const Text('Connect Now'),
          ),
        ],
      ),
    );
  }

  void _showErrorDialog(String errorMessage, int statusCode) {
    // Parse error message for user-friendly display
    String title = 'Generation Failed';
    String message = errorMessage;
    IconData icon = Icons.error_outline;
    Color iconColor = AppColors.error;

    // Check for quota/rate limit errors
    if (errorMessage.contains('quota') || 
        errorMessage.contains('429') || 
        errorMessage.contains('rate limit') ||
        errorMessage.contains('exceeded')) {
      title = 'AI Service Busy';
      message = 'The AI service has reached its usage limit. Please try again in a few minutes.\n\nIf this persists, the service quota may need to be upgraded.';
      icon = Icons.hourglass_empty;
      iconColor = AppColors.warning;
    } else if (statusCode == 500) {
      title = 'Server Error';
      message = 'Something went wrong on our servers. Please try again later.\n\nIf the problem persists, contact support.';
    } else if (statusCode == 503) {
      title = 'Service Unavailable';
      message = 'The AI service is temporarily unavailable. Please try again in a few minutes.';
      icon = Icons.cloud_off;
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(icon, color: iconColor, size: 28),
            const SizedBox(width: 12),
            Expanded(child: Text(title)),
          ],
        ),
        content: Text(
          message,
          style: AppTextStyles.body.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              _generateContent(); // Retry
            },
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Try Again'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: const Text('Instant Post'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => context.pop(),
        ),
      ),
      body: _isCheckingConnection
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header with icon
                    Center(
                      child: Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.auto_awesome,
                          size: 48,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Title
                    Center(
                      child: Text(
                        'Create AI-Powered Post',
                        style: AppTextStyles.h2,
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: Text(
                        'Describe what you want to post and our AI will\ngenerate engaging content for you',
                        style: AppTextStyles.body.copyWith(
                          color: AppColors.textSecondary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 32),

                    // Connection Status
                    _buildConnectionStatus(),
                    const SizedBox(height: 24),

                    // Platform Selector (currently only Facebook)
                    Text(
                      'Platform',
                      style: AppTextStyles.bodyMedium.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buildPlatformSelector(),
                    const SizedBox(height: 24),

                    // Image Picker
                    Text(
                      'Add Image (Optional)',
                      style: AppTextStyles.bodyMedium.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buildImagePicker(),
                    const SizedBox(height: 24),

                    // Prompt Input
                    Text(
                      'What do you want to post about?',
                      style: AppTextStyles.bodyMedium.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _promptController,
                      maxLines: 5,
                      maxLength: 500,
                      decoration: InputDecoration(
                        hintText:
                            'e.g., "Promote our new iced coffee for summer, make it look refreshing and appealing to young customers"',
                        hintStyle: AppTextStyles.body.copyWith(
                          color: AppColors.textSecondary.withOpacity(0.5),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        filled: true,
                        fillColor: AppColors.surface,
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please describe what you want to post';
                        }
                        if (value.trim().length < 10) {
                          return 'Please provide more details (at least 10 characters)';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    // Example prompts
                    Text(
                      'Example prompts:',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buildExamplePrompts(),
                    const SizedBox(height: 32),

                    // Generate Button
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton.icon(
                        onPressed: _isLoading ? null : _generateContent,
                        icon: _isLoading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.auto_awesome),
                        label: Text(
                          _isLoading ? 'Generating...' : 'Generate Content',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildConnectionStatus() {
    final isConnected = _connectionStatus?.connected ?? false;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isConnected
            ? AppColors.success.withOpacity(0.1)
            : AppColors.warning.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isConnected
              ? AppColors.success.withOpacity(0.3)
              : AppColors.warning.withOpacity(0.3),
        ),
      ),
      child: Row(
        children: [
          Icon(
            isConnected ? Icons.check_circle : Icons.warning_amber,
            color: isConnected ? AppColors.success : AppColors.warning,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isConnected
                      ? 'Connected to ${_connectionStatus?.pageName ?? "Facebook Page"}'
                      : 'Facebook Page not connected',
                  style: AppTextStyles.bodyMedium.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (!isConnected) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Connect your page to use Instant Post',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (!isConnected)
            TextButton(
              onPressed: () => context.push('/connect-accounts'),
              child: const Text('Connect'),
            ),
        ],
      ),
    );
  }

  Widget _buildPlatformSelector() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF1877F2).withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.facebook,
              color: Color(0xFF1877F2),
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Facebook',
                  style: AppTextStyles.bodyMedium.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  'Post to your Facebook Page',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            Icons.check_circle,
            color: AppColors.primary,
          ),
        ],
      ),
    );
  }

  Widget _buildImagePicker() {
    return GestureDetector(
      onTap: _pickImage,
      child: Container(
        height: _selectedImage != null ? 200 : 120,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: _selectedImage != null ? AppColors.primary : AppColors.divider,
            width: _selectedImage != null ? 2 : 1,
          ),
        ),
        child: _selectedImage != null
            ? Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.file(
                      _selectedImage!,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Row(
                      children: [
                        // Change image button
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: IconButton(
                            icon: const Icon(Icons.edit, color: Colors.white, size: 20),
                            onPressed: _pickImage,
                            tooltip: 'Change image',
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Remove image button
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: IconButton(
                            icon: const Icon(Icons.close, color: Colors.white, size: 20),
                            onPressed: () => setState(() => _selectedImage = null),
                            tooltip: 'Remove image',
                          ),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    bottom: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.success,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.check, color: Colors.white, size: 14),
                          SizedBox(width: 4),
                          Text(
                            'Image selected',
                            style: TextStyle(color: Colors.white, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.add_photo_alternate_outlined,
                    size: 40,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Tap to add an image',
                    style: AppTextStyles.body.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Or leave empty to use AI-generated image',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.textSecondary.withOpacity(0.7),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildExamplePrompts() {
    final examples = [
      'Promote a weekend sale with 20% off all items',
      'Share behind-the-scenes of our kitchen',
      'Announce our new product launch',
      'Thank our customers for their support',
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: examples.map((example) {
        return InkWell(
          onTap: () {
            _promptController.text = example;
          },
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.divider),
            ),
            child: Text(
              example,
              style: AppTextStyles.caption.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

