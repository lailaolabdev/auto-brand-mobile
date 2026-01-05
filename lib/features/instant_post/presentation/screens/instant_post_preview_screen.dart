import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:dio/dio.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../../shared/widgets/app_snackbar.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../data/repositories/instant_post_repository.dart';

/// Facebook-style preview screen for instant post
class InstantPostPreviewScreen extends StatefulWidget {
  final String sessionId;
  final String generatedText;
  final List<String> generatedHashtags;
  final String? imageUrl;
  final List<String>? imageUrls;
  final String? imageDescription;
  final String? connectionId;
  final String? pageName;

  const InstantPostPreviewScreen({
    super.key,
    required this.sessionId,
    required this.generatedText,
    required this.generatedHashtags,
    this.imageUrl,
    this.imageUrls,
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
  bool _isPublishing = false;
  bool _isEditing = false;

  late String _currentText;
  late List<String> _currentHashtags;
  late List<String> _currentImageUrls;

  @override
  void initState() {
    super.initState();
    _currentText = widget.generatedText;
    _currentHashtags = List.from(widget.generatedHashtags);
    // Initialize image URLs from either imageUrls list or single imageUrl
    if (widget.imageUrls != null && widget.imageUrls!.isNotEmpty) {
      _currentImageUrls = List.from(widget.imageUrls!);
    } else if (widget.imageUrl != null && widget.imageUrl!.isNotEmpty) {
      _currentImageUrls = [widget.imageUrl!];
    } else {
      _currentImageUrls = [];
    }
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

  Future<void> _publish() async {
    if (widget.connectionId == null) {
      AppSnackBar.showError(context, 'No social connection found');
      return;
    }

    final confirmed = await AppDialog.showConfirm(
      context: context,
      title: 'Post Now?',
      message:
          'This will be posted to ${widget.pageName ?? "your Facebook Page"}.',
      confirmText: 'Post',
    );

    if (confirmed != true) return;

    setState(() => _isPublishing = true);

    try {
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
        _currentText = _textController.text;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: _buildAppBar(),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Page info header
                  _buildPageHeader(),

                  // Caption section
                  _buildCaptionSection(),

                  // Images grid
                  if (_currentImageUrls.isNotEmpty) _buildImagesSection(),

                  const SizedBox(height: 100),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomSheet: _buildBottomBar(),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: Colors.white,
      elevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back, color: Colors.black87),
        onPressed: () => context.pop(),
      ),
      title: const Text(
        'Preview',
        style: TextStyle(
          color: Colors.black87,
          fontWeight: FontWeight.w600,
          fontSize: 18,
        ),
      ),
      centerTitle: true,
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(height: 1, color: Colors.grey[200]),
      ),
    );
  }

  Widget _buildPageHeader() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF1877F2).withOpacity(0.1),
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
                  widget.pageName ?? 'Facebook Page',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
                Row(
                  children: [
                    Icon(Icons.public, size: 12, color: Colors.grey[600]),
                    const SizedBox(width: 4),
                    Text(
                      'Public · Just now',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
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

  Widget _buildCaptionSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Edit controls
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                onPressed: _toggleEditMode,
                icon: Icon(
                  _isEditing ? Icons.check : Icons.edit_outlined,
                  size: 18,
                ),
                label: Text(_isEditing ? 'Done' : 'Edit'),
                style: TextButton.styleFrom(
                  foregroundColor: Colors.grey[700],
                ),
              ),
              TextButton.icon(
                onPressed: _isRegeneratingText ? null : _regenerateText,
                icon: _isRegeneratingText
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh, size: 18),
                label: const Text('Regenerate'),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF1877F2),
                ),
              ),
            ],
          ),

          // Caption text
          if (_isEditing)
            TextField(
              controller: _textController,
              maxLines: null,
              minLines: 3,
              style: const TextStyle(fontSize: 15),
              decoration: InputDecoration(
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: Colors.grey[300]!),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: Color(0xFF1877F2)),
                ),
              ),
            )
          else
            Text(
              _displayTextWithHashtags,
              style: const TextStyle(fontSize: 15, height: 1.4),
            ),

          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _buildImagesSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final imageCount = _currentImageUrls.length;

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
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: CachedNetworkImage(
        imageUrl: _currentImageUrls[0],
        width: width,
        height: width * 0.75,
        fit: BoxFit.cover,
        placeholder: (context, url) => Container(
          height: width * 0.75,
          color: Colors.grey[200],
          child: const Center(child: CircularProgressIndicator()),
        ),
        errorWidget: (context, url, error) => Container(
          height: width * 0.75,
          color: Colors.grey[200],
          child: const Icon(Icons.broken_image, size: 48, color: Colors.grey),
        ),
      ),
    );
  }

  Widget _buildTwoImages(double width) {
    final imageSize = (width - 4) / 2;
    return Row(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(12),
              bottomLeft: Radius.circular(12),
            ),
            child: CachedNetworkImage(
              imageUrl: _currentImageUrls[0],
              height: imageSize,
              fit: BoxFit.cover,
              placeholder: (context, url) => Container(
                height: imageSize,
                color: Colors.grey[200],
              ),
              errorWidget: (context, url, error) => Container(
                height: imageSize,
                color: Colors.grey[200],
                child: const Icon(Icons.broken_image, color: Colors.grey),
              ),
            ),
          ),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: ClipRRect(
            borderRadius: const BorderRadius.only(
              topRight: Radius.circular(12),
              bottomRight: Radius.circular(12),
            ),
            child: CachedNetworkImage(
              imageUrl: _currentImageUrls[1],
              height: imageSize,
              fit: BoxFit.cover,
              placeholder: (context, url) => Container(
                height: imageSize,
                color: Colors.grey[200],
              ),
              errorWidget: (context, url, error) => Container(
                height: imageSize,
                color: Colors.grey[200],
                child: const Icon(Icons.broken_image, color: Colors.grey),
              ),
            ),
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
        Expanded(
          child: ClipRRect(
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(12),
              bottomLeft: Radius.circular(12),
            ),
            child: CachedNetworkImage(
              imageUrl: _currentImageUrls[0],
              height: smallSize * 2 + 4,
              fit: BoxFit.cover,
              placeholder: (context, url) => Container(
                height: smallSize * 2 + 4,
                color: Colors.grey[200],
              ),
              errorWidget: (context, url, error) => Container(
                height: smallSize * 2 + 4,
                color: Colors.grey[200],
                child: const Icon(Icons.broken_image, color: Colors.grey),
              ),
            ),
          ),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Column(
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.only(
                  topRight: Radius.circular(12),
                ),
                child: CachedNetworkImage(
                  imageUrl: _currentImageUrls[1],
                  height: smallSize,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  placeholder: (context, url) => Container(
                    height: smallSize,
                    color: Colors.grey[200],
                  ),
                  errorWidget: (context, url, error) => Container(
                    height: smallSize,
                    color: Colors.grey[200],
                    child: const Icon(Icons.broken_image, color: Colors.grey),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              ClipRRect(
                borderRadius: const BorderRadius.only(
                  bottomRight: Radius.circular(12),
                ),
                child: CachedNetworkImage(
                  imageUrl: _currentImageUrls[2],
                  height: smallSize,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  placeholder: (context, url) => Container(
                    height: smallSize,
                    color: Colors.grey[200],
                  ),
                  errorWidget: (context, url, error) => Container(
                    height: smallSize,
                    color: Colors.grey[200],
                    child: const Icon(Icons.broken_image, color: Colors.grey),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBottomBar() {
    return Container(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 12,
        bottom: MediaQuery.of(context).padding.bottom + 12,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          // Back button
          OutlinedButton(
            onPressed: () => context.pop(),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              side: BorderSide(color: Colors.grey[300]!),
            ),
            child: const Text('Back'),
          ),
          const SizedBox(width: 12),
          // Post button
          Expanded(
            child: ElevatedButton(
              onPressed: _isPublishing ? null : _publish,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1877F2),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                elevation: 0,
              ),
              child: _isPublishing
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text(
                      'Post Now',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
