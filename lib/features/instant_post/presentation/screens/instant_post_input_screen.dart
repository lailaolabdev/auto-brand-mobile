import 'dart:io';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../shared/widgets/app_snackbar.dart';
import '../../data/repositories/instant_post_repository.dart';
import '../../data/models/instant_post_model.dart';

/// Facebook-style instant post creation screen
class InstantPostInputScreen extends StatefulWidget {
  const InstantPostInputScreen({super.key});

  @override
  State<InstantPostInputScreen> createState() => _InstantPostInputScreenState();
}

class _InstantPostInputScreenState extends State<InstantPostInputScreen> {
  final _repository = InstantPostRepository();
  final _textController = TextEditingController();
  final _imagePicker = ImagePicker();

  static const int maxImages = 3;

  bool _isLoading = false;
  bool _isCheckingConnection = true;
  ConnectionCheckResponse? _connectionStatus;
  final String _selectedPlatform = 'facebook';
  final List<File> _selectedImages = [];

  @override
  void initState() {
    super.initState();
    _checkConnection();
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  bool get _canPost =>
      _textController.text.trim().isNotEmpty || _selectedImages.isNotEmpty;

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

  Future<void> _pickImages() async {
    if (_selectedImages.length >= maxImages) {
      AppSnackBar.showWarning(context, 'Maximum $maxImages images allowed');
      return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.blue.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.photo_library, color: Colors.blue),
                ),
                title: const Text('Photo Library'),
                subtitle: Text('Select up to ${maxImages - _selectedImages.length} photos'),
                onTap: () {
                  Navigator.pop(context);
                  _getImagesFromGallery();
                },
              ),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.green.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.camera_alt, color: Colors.green),
                ),
                title: const Text('Camera'),
                subtitle: const Text('Take a photo'),
                onTap: () {
                  Navigator.pop(context);
                  _getImageFromCamera();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _getImagesFromGallery() async {
    try {
      final remaining = maxImages - _selectedImages.length;
      final pickedFiles = await _imagePicker.pickMultiImage(
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 85,
        limit: remaining,
      );

      if (pickedFiles.isNotEmpty) {
        setState(() {
          for (var file in pickedFiles) {
            if (_selectedImages.length < maxImages) {
              _selectedImages.add(File(file.path));
            }
          }
        });
      }
    } catch (e) {
      print('Error picking images: $e');
      if (mounted) {
        AppSnackBar.showError(context, 'Failed to pick images');
      }
    }
  }

  Future<void> _getImageFromCamera() async {
    try {
      final pickedFile = await _imagePicker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 85,
      );

      if (pickedFile != null && _selectedImages.length < maxImages) {
        setState(() {
          _selectedImages.add(File(pickedFile.path));
        });
      }
    } catch (e) {
      print('Error taking photo: $e');
      if (mounted) {
        AppSnackBar.showError(context, 'Failed to take photo');
      }
    }
  }

  void _removeImage(int index) {
    setState(() {
      _selectedImages.removeAt(index);
    });
  }

  Future<void> _generateContent() async {
    if (!_canPost) return;

    if (_connectionStatus?.connected != true) {
      _showConnectDialog();
      return;
    }

    setState(() => _isLoading = true);

    try {
      final response = await _repository.generateContent(
        prompt: _textController.text.trim(),
        platform: _selectedPlatform,
        imageFiles: _selectedImages.isNotEmpty ? _selectedImages : null,
      );

      if (mounted) {
        context.push(
          '/instant-post/preview',
          extra: {
            'sessionId': response.sessionId,
            'generatedText': response.generatedText,
            'generatedHashtags': response.generatedHashtags,
            'imageUrl': response.imageUrl,
            'imageUrls': response.imageUrls,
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

        if (errorData?['requires_connect'] == true) {
          _showConnectDialog();
        } else {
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF1877F2).withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.facebook, color: Color(0xFF1877F2)),
            ),
            const SizedBox(width: 12),
            const Text('Connect Page'),
          ],
        ),
        content: const Text(
          'Connect your Facebook Page to start posting.',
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
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1877F2),
              foregroundColor: Colors.white,
            ),
            child: const Text('Connect'),
          ),
        ],
      ),
    );
  }

  void _showErrorDialog(String errorMessage, int statusCode) {
    String title = 'Something went wrong';
    String message = errorMessage;
    IconData icon = Icons.error_outline;
    Color iconColor = Colors.red;

    if (errorMessage.contains('quota') ||
        errorMessage.contains('429') ||
        errorMessage.contains('rate limit')) {
      title = 'Please try again';
      message = 'The AI service is temporarily busy. Try again in a moment.';
      icon = Icons.hourglass_empty;
      iconColor = Colors.orange;
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(icon, color: iconColor),
            const SizedBox(width: 12),
            Expanded(child: Text(title, style: const TextStyle(fontSize: 18))),
          ],
        ),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _generateContent();
            },
            child: const Text('Try Again'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: _buildAppBar(),
      body: _isCheckingConnection
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // Not connected banner
                if (_connectionStatus?.connected != true) _buildConnectBanner(),

                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Page info row
                        _buildPageInfoRow(),

                        // Text input area
                        _buildTextInput(),

                        // Selected images preview
                        if (_selectedImages.isNotEmpty) _buildImageGrid(),
                      ],
                    ),
                  ),
                ),

                // Bottom toolbar
                _buildBottomToolbar(),
              ],
            ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: Colors.white,
      elevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.close, color: Colors.black87),
        onPressed: () => context.pop(),
      ),
      title: const Text(
        'Create post',
        style: TextStyle(
          color: Colors.black87,
          fontWeight: FontWeight.w600,
          fontSize: 18,
        ),
      ),
      centerTitle: true,
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: TextButton(
            onPressed: _canPost && !_isLoading ? _generateContent : null,
            style: TextButton.styleFrom(
              backgroundColor:
                  _canPost ? const Color(0xFF1877F2) : Colors.grey[300],
              foregroundColor: _canPost ? Colors.white : Colors.grey[600],
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(6),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16),
            ),
            child: _isLoading
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text(
                    'Next',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
          ),
        ),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(
          height: 1,
          color: Colors.grey[200],
        ),
      ),
    );
  }

  Widget _buildConnectBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      color: Colors.orange[50],
      child: Row(
        children: [
          Icon(Icons.info_outline, color: Colors.orange[700], size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Connect your Facebook Page to post',
              style: TextStyle(color: Colors.orange[900], fontSize: 13),
            ),
          ),
          TextButton(
            onPressed: () => context.push('/connect-accounts'),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              minimumSize: Size.zero,
            ),
            child: const Text('Connect'),
          ),
        ],
      ),
    );
  }

  Widget _buildPageInfoRow() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          // Page avatar
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF1877F2).withOpacity(0.1),
              border: Border.all(
                color: const Color(0xFF1877F2).withOpacity(0.3),
                width: 2,
              ),
            ),
            child: const Icon(
              Icons.facebook,
              color: Color(0xFF1877F2),
              size: 28,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _connectionStatus?.pageName ?? 'Facebook Page',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.public, size: 12, color: Colors.grey[700]),
                          const SizedBox(width: 4),
                          Text(
                            'Public',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[700],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextInput() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: TextField(
        controller: _textController,
        maxLines: null,
        minLines: 3,
        style: const TextStyle(fontSize: 18),
        decoration: InputDecoration(
          hintText: "What's on your mind?",
          hintStyle: TextStyle(
            color: Colors.grey[400],
            fontSize: 18,
          ),
          border: InputBorder.none,
          contentPadding: EdgeInsets.zero,
        ),
        onChanged: (_) => setState(() {}),
      ),
    );
  }

  Widget _buildImageGrid() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final imageCount = _selectedImages.length;

          if (imageCount == 1) {
            return _buildSingleImage(constraints.maxWidth);
          } else if (imageCount == 2) {
            return _buildTwoImages(constraints.maxWidth);
          } else {
            return _buildThreeImages(constraints.maxWidth);
          }
        },
      ),
    );
  }

  Widget _buildSingleImage(double width) {
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.file(
            _selectedImages[0],
            width: width,
            height: width * 0.75,
            fit: BoxFit.cover,
          ),
        ),
        _buildRemoveButton(0),
      ],
    );
  }

  Widget _buildTwoImages(double width) {
    final imageSize = (width - 4) / 2;
    return Row(
      children: [
        Expanded(
          child: Stack(
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(12),
                  bottomLeft: Radius.circular(12),
                ),
                child: Image.file(
                  _selectedImages[0],
                  height: imageSize,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
              ),
              _buildRemoveButton(0),
            ],
          ),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Stack(
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.only(
                  topRight: Radius.circular(12),
                  bottomRight: Radius.circular(12),
                ),
                child: Image.file(
                  _selectedImages[1],
                  height: imageSize,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
              ),
              _buildRemoveButton(1),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildThreeImages(double width) {
    final smallSize = (width - 4) / 2;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Left large image
        Expanded(
          child: Stack(
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(12),
                  bottomLeft: Radius.circular(12),
                ),
                child: Image.file(
                  _selectedImages[0],
                  height: smallSize * 2 + 4,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
              ),
              _buildRemoveButton(0),
            ],
          ),
        ),
        const SizedBox(width: 4),
        // Right column with 2 images
        Expanded(
          child: Column(
            children: [
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.only(
                      topRight: Radius.circular(12),
                    ),
                    child: Image.file(
                      _selectedImages[1],
                      height: smallSize,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                  _buildRemoveButton(1),
                ],
              ),
              const SizedBox(height: 4),
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.only(
                      bottomRight: Radius.circular(12),
                    ),
                    child: Image.file(
                      _selectedImages[2],
                      height: smallSize,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                  _buildRemoveButton(2),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRemoveButton(int index) {
    return Positioned(
      top: 8,
      right: 8,
      child: GestureDetector(
        onTap: () => _removeImage(index),
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: const BoxDecoration(
            color: Colors.black54,
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.close,
            color: Colors.white,
            size: 18,
          ),
        ),
      ),
    );
  }

  Widget _buildBottomToolbar() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Colors.grey[200]!)),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Row(
            children: [
              _buildToolbarButton(
                icon: Icons.photo_library_outlined,
                label: 'Photo',
                color: Colors.green,
                onTap: _pickImages,
                badge: _selectedImages.isNotEmpty
                    ? '${_selectedImages.length}/$maxImages'
                    : null,
              ),
              _buildToolbarButton(
                icon: Icons.auto_awesome,
                label: 'AI Generate',
                color: Colors.purple,
                onTap: () {
                  // Placeholder for future AI image generation
                  AppSnackBar.showInfo(
                    context,
                    'AI will generate content based on your text',
                  );
                },
              ),
              _buildToolbarButton(
                icon: Icons.tag,
                label: 'Hashtags',
                color: Colors.blue,
                onTap: () {
                  AppSnackBar.showInfo(
                    context,
                    'AI will generate relevant hashtags',
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildToolbarButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
    String? badge,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(icon, color: color, size: 26),
                  if (badge != null)
                    Positioned(
                      top: -6,
                      right: -10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          badge,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  color: Colors.grey[700],
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
