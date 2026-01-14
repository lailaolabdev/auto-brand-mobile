import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../shared/widgets/app_snackbar.dart';

/// Model for post version
class PostVersion {
  final String id;
  final String postId;
  final int versionNumber;
  final String caption;
  final String imageUrl;
  final bool isSelected;
  final String? feedback;
  final DateTime createdAt;

  PostVersion({
    required this.id,
    required this.postId,
    required this.versionNumber,
    required this.caption,
    required this.imageUrl,
    required this.isSelected,
    this.feedback,
    required this.createdAt,
  });

  factory PostVersion.fromJson(Map<String, dynamic> json) {
    return PostVersion(
      id: json['id'] ?? '',
      postId: json['post_id'] ?? '',
      versionNumber: json['version_number'] ?? 1,
      caption: json['caption'] ?? '',
      imageUrl: json['image_url'] ?? '',
      isSelected: json['is_selected'] ?? false,
      feedback: json['feedback'],
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : DateTime.now(),
    );
  }
}

/// Screen to display and select from post versions
class PostVersionsScreen extends StatefulWidget {
  final String postId;

  const PostVersionsScreen({super.key, required this.postId});

  @override
  State<PostVersionsScreen> createState() => _PostVersionsScreenState();
}

class _PostVersionsScreenState extends State<PostVersionsScreen> {
  bool _isLoading = true;
  bool _isSelecting = false;
  List<PostVersion> _versions = [];
  int _regenerateCount = 0;
  int _maxRegenerations = 3;
  bool _canRegenerate = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadVersions();
  }

  Future<void> _loadVersions() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final dio = DioClient().dio;
      final response = await dio.get('/posts/${widget.postId}/versions');

      final data = response.data;
      final versionsList = data['versions'] as List? ?? [];

      setState(() {
        _versions =
            versionsList.map((v) => PostVersion.fromJson(v)).toList();
        _regenerateCount = data['regenerate_count'] ?? 0;
        _maxRegenerations = data['max_regenerations'] ?? 3;
        _canRegenerate = data['can_regenerate'] ?? true;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _selectVersion(PostVersion version) async {
    if (version.isSelected) return;

    setState(() => _isSelecting = true);

    try {
      final dio = DioClient().dio;
      await dio.post('/posts/${widget.postId}/versions/${version.id}/select');

      if (mounted) {
        AppSnackBar.showSuccess(
          context,
          'Selected version ${version.versionNumber}',
        );
        await _loadVersions();
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.showError(context, 'Failed to select version: $e');
      }
    } finally {
      setState(() => _isSelecting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: const Text('Content Versions'),
        actions: [
          if (!_isLoading)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: _canRegenerate
                        ? AppColors.primary.withValues(alpha: 0.1)
                        : AppColors.error.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '$_regenerateCount/$_maxRegenerations used',
                    style: AppTextStyles.small.copyWith(
                      color: _canRegenerate ? AppColors.primary : AppColors.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 48, color: AppColors.error),
            const SizedBox(height: 16),
            Text('Error loading versions', style: AppTextStyles.h3),
            const SizedBox(height: 8),
            Text(_error!, style: AppTextStyles.body),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _loadVersions,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (_versions.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.layers_outlined, size: 48, color: AppColors.textSecondary),
            const SizedBox(height: 16),
            Text('No versions yet', style: AppTextStyles.h3),
            const SizedBox(height: 8),
            Text(
              'Use AI Chat to regenerate content\nand create new versions',
              textAlign: TextAlign.center,
              style: AppTextStyles.body.copyWith(color: AppColors.textSecondary),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadVersions,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _versions.length,
        itemBuilder: (context, index) {
          final version = _versions[index];
          return _buildVersionCard(version);
        },
      ),
    );
  }

  Widget _buildVersionCard(PostVersion version) {
    final isSelected = version.isSelected;

    return GestureDetector(
      onTap: _isSelecting ? null : () => _selectVersion(version),
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: isSelected
              ? Border.all(color: AppColors.primary, width: 2)
              : null,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.primary.withValues(alpha: 0.1)
                    : AppColors.background,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(16),
                ),
              ),
              child: Row(
                children: [
                  // Version badge
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected ? AppColors.primary : AppColors.surface,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      version.versionNumber == 1
                          ? 'Original'
                          : 'Version ${version.versionNumber}',
                      style: AppTextStyles.small.copyWith(
                        color: isSelected ? Colors.white : AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (isSelected)
                    Row(
                      children: [
                        Icon(Icons.check_circle, color: AppColors.primary, size: 20),
                        const SizedBox(width: 4),
                        Text(
                          'Active',
                          style: AppTextStyles.small.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    )
                  else
                    Text(
                      'Tap to select',
                      style: AppTextStyles.small.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),

            // Image
            if (version.imageUrl.isNotEmpty)
              ClipRRect(
                child: CachedNetworkImage(
                  imageUrl: version.imageUrl,
                  height: 200,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  placeholder: (context, url) => Container(
                    height: 200,
                    color: AppColors.background,
                    child: const Center(child: CircularProgressIndicator()),
                  ),
                  errorWidget: (context, url, error) => Container(
                    height: 200,
                    color: AppColors.background,
                    child: Icon(Icons.image, size: 48, color: AppColors.textSecondary),
                  ),
                ),
              ),

            // Caption
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    version.caption,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.body,
                  ),
                  if (version.feedback != null && version.feedback!.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.chat_bubble_outline,
                            size: 16,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Feedback: "${version.feedback}"',
                              style: AppTextStyles.small.copyWith(
                                color: AppColors.textSecondary,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
