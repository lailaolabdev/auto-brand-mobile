import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:dio/dio.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../shared/widgets/app_snackbar.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../data/repositories/instant_post_repository.dart';

/// Screen for previewing and editing generated instant post content
class InstantPostPreviewScreen extends StatefulWidget {
  final String sessionId;
  final String generatedText;
  final List<String> generatedHashtags;
  final String? imageUrl;
  final String? imageDescription;
  final String? connectionId;
  final String? pageName;

  const InstantPostPreviewScreen({
    super.key,
    required this.sessionId,
    required this.generatedText,
    required this.generatedHashtags,
    this.imageUrl,
    this.imageDescription,
    this.connectionId,
    this.pageName,
  });

  @override
  State<InstantPostPreviewScreen> createState() =>
      _InstantPostPreviewScreenState();
}

class _InstantPostPreviewScreenState extends State<InstantPostPreviewScreen> {
  final _repository = InstantPostRepository();
  final _textController = TextEditingController();

  bool _isRegeneratingText = false;
  bool _isRegeneratingImage = false;
  bool _isPublishing = false;
  bool _isEditing = false;

  late String _currentText;
  late List<String> _currentHashtags;
  String? _currentImageUrl;

  @override
  void initState() {
    super.initState();
    _currentText = widget.generatedText;
    _currentHashtags = List.from(widget.generatedHashtags);
    _currentImageUrl = widget.imageUrl;
    _textController.text = _currentText;
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  String get _displayTextWithHashtags {
    final hashtags = _currentHashtags.map((h) => '#$h').join(' ');
    return '$_currentText\n\n$hashtags';
  }

  Future<void> _regenerateText() async {
    setState(() => _isRegeneratingText = true);

    try {
      final response = await _repository.regenerateText(widget.sessionId);
      setState(() {
        _currentText = response.generatedText;
        _currentHashtags = response.generatedHashtags;
        _textController.text = _currentText;
      });

      if (mounted) {
        AppSnackBar.showSuccess(context, 'Text regenerated!');
      }
    } on DioException catch (e) {
      print('Error regenerating text: $e');
      if (mounted) {
        AppSnackBar.showError(
          context,
          e.response?.data['error'] ?? 'Failed to regenerate text',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isRegeneratingText = false);
      }
    }
  }

  Future<void> _regenerateImage() async {
    setState(() => _isRegeneratingImage = true);

    try {
      final response = await _repository.regenerateImage(widget.sessionId);
      setState(() {
        _currentImageUrl = response.imageUrl;
      });

      if (mounted) {
        AppSnackBar.showSuccess(context, 'Image regenerated!');
      }
    } on DioException catch (e) {
      print('Error regenerating image: $e');
      if (mounted) {
        AppSnackBar.showError(
          context,
          e.response?.data['error'] ?? 'Failed to regenerate image',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isRegeneratingImage = false);
      }
    }
  }

  Future<void> _publish() async {
    if (widget.connectionId == null) {
      AppSnackBar.showError(context, 'No social connection found');
      return;
    }

    // Confirm before publishing
    final confirmed = await AppDialog.showConfirm(
      context: context,
      title: 'Publish Now?',
      message:
          'This will post immediately to your Facebook Page (${widget.pageName ?? "connected page"}).',
      confirmText: 'Publish',
    );

    if (confirmed != true) return;

    setState(() => _isPublishing = true);

    try {
      // If text was edited, send the final text
      final finalText = _isEditing || _textController.text != widget.generatedText
          ? '$_currentText\n\n${_currentHashtags.map((h) => '#$h').join(' ')}'
          : null;

      final response = await _repository.publish(
        sessionId: widget.sessionId,
        socialConnectionId: widget.connectionId!,
        finalText: finalText,
      );

      if (response.success) {
        if (mounted) {
          // Navigate to success screen
          context.pushReplacement(
            '/instant-post/success',
            extra: {
              'postUrl': response.postUrl,
              'externalPostId': response.externalPostId,
              'pageName': widget.pageName,
            },
          );
        }
      } else {
        if (mounted) {
          AppSnackBar.showError(
            context,
            response.errorMessage ?? 'Failed to publish',
          );
        }
      }
    } on DioException catch (e) {
      print('Error publishing: $e');
      if (mounted) {
        AppSnackBar.showError(
          context,
          e.response?.data['error'] ?? 'Failed to publish',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isPublishing = false);
      }
    }
  }

  void _toggleEditMode() {
    setState(() {
      _isEditing = !_isEditing;
      if (!_isEditing) {
        // Save changes when exiting edit mode
        _currentText = _textController.text;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: const Text('Preview Post'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Image Preview
                  _buildImagePreview(),
                  const SizedBox(height: 16),

                  // Regenerate Image Button
                  Center(
                    child: TextButton.icon(
                      onPressed: _isRegeneratingImage ? null : _regenerateImage,
                      icon: _isRegeneratingImage
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.refresh),
                      label: Text(
                        _isRegeneratingImage
                            ? 'Regenerating...'
                            : 'Regenerate Image',
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Caption Section
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Caption',
                        style: AppTextStyles.h3,
                      ),
                      Row(
                        children: [
                          // Edit/Done button
                          TextButton.icon(
                            onPressed: _toggleEditMode,
                            icon: Icon(_isEditing ? Icons.check : Icons.edit),
                            label: Text(_isEditing ? 'Done' : 'Edit'),
                          ),
                          // Regenerate Text button
                          TextButton.icon(
                            onPressed:
                                _isRegeneratingText ? null : _regenerateText,
                            icon: _isRegeneratingText
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.refresh),
                            label: const Text('Regenerate'),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Caption Text
                  _isEditing
                      ? TextField(
                          controller: _textController,
                          maxLines: null,
                          minLines: 4,
                          decoration: InputDecoration(
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            filled: true,
                            fillColor: AppColors.surface,
                          ),
                        )
                      : Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.divider),
                          ),
                          child: Text(
                            _displayTextWithHashtags,
                            style: AppTextStyles.body,
                          ),
                        ),
                  const SizedBox(height: 24),

                  // Posting To Section
                  Container(
                    padding: const EdgeInsets.all(16),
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
                                'Posting to:',
                                style: AppTextStyles.caption.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              Text(
                                widget.pageName ?? 'Facebook Page',
                                style: AppTextStyles.bodyMedium.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.check_circle,
                          color: AppColors.success,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Bottom Action Bar
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 10,
                  offset: const Offset(0, -5),
                ),
              ],
            ),
            child: SafeArea(
              child: Row(
                children: [
                  // Back button
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => context.pop(),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text('Back'),
                    ),
                  ),
                  const SizedBox(width: 16),
                  // Publish button
                  Expanded(
                    flex: 2,
                    child: ElevatedButton.icon(
                      onPressed: _isPublishing ? null : _publish,
                      icon: _isPublishing
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.send),
                      label: Text(
                        _isPublishing ? 'Publishing...' : 'Post Now',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImagePreview() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: AspectRatio(
        aspectRatio: 1,
        child: _currentImageUrl != null
            ? Stack(
                fit: StackFit.expand,
                children: [
                  CachedNetworkImage(
                    imageUrl: _currentImageUrl!,
                    fit: BoxFit.cover,
                    placeholder: (context, url) => Container(
                      color: AppColors.divider,
                      child: const Center(
                        child: CircularProgressIndicator(),
                      ),
                    ),
                    errorWidget: (context, url, error) => Container(
                      color: AppColors.divider,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.broken_image,
                            size: 48,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Failed to load image',
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_isRegeneratingImage)
                    Container(
                      color: Colors.black.withOpacity(0.5),
                      child: const Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(color: Colors.white),
                            SizedBox(height: 16),
                            Text(
                              'Generating new image...',
                              style: TextStyle(color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              )
            : Container(
                color: AppColors.divider,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.image,
                      size: 64,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'No image generated',
                      style: AppTextStyles.body.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _regenerateImage,
                      child: const Text('Generate Image'),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

