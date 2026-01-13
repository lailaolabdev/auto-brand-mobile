import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'dart:io';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/network/dio_client.dart';
import '../../data/models/host_image_model.dart';
import '../../data/repositories/host_image_repository.dart';

/// Maximum number of host/presenter images allowed per brand
const int maxHostImages = 5;

class HostImagesScreen extends StatefulWidget {
  const HostImagesScreen({super.key});

  @override
  State<HostImagesScreen> createState() => _HostImagesScreenState();
}

class _HostImagesScreenState extends State<HostImagesScreen> {
  final _repository = HostImageRepository();
  final _picker = ImagePicker();

  List<HostImage> _hostImages = [];
  List<File> _pendingFiles = []; // New files not yet uploaded
  int _defaultIndex = 0; // Index of default image (in combined list)
  
  String? _brandId;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _error;
  bool _hasAddedImages = false; // Track if user added images during this session
  int _initialImageCount = 0; // Track initial count to detect additions

  int get _totalImages => _hostImages.length + _pendingFiles.length;
  bool get _canAddMoreImages => _totalImages < maxHostImages;
  bool get _hasPendingChanges => _pendingFiles.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _loadBrandAndImages();
  }

  Future<void> _loadBrandAndImages() async {
    try {
      // Get current brand ID
      final dio = DioClient().dio;
      final response = await dio.get('/brands/current');
      final brandId = response.data['id'] as String?;

      if (brandId == null) {
        throw Exception('No brand selected');
      }

      setState(() => _brandId = brandId);
      await _loadHostImages(isInitialLoad: true);
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _loadHostImages({bool isInitialLoad = false}) async {
    if (_brandId == null) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final images = await _repository.listHostImages(_brandId!);
      setState(() {
        _hostImages = images;
        _isLoading = false;
        
        // Track initial count on first load
        if (isInitialLoad) {
          _initialImageCount = images.length;
        } else {
          // If current count > initial, user has added images
          if (images.length > _initialImageCount) {
            _hasAddedImages = true;
          }
        }
        
        // Find current default index
        for (int i = 0; i < _hostImages.length; i++) {
          if (_hostImages[i].isDefault) {
            _defaultIndex = i;
            break;
          }
        }
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _pickImages() async {
    if (!_canAddMoreImages) {
      _showSnackBar('ສູງສຸດ $maxHostImages ຮູບເທົ່ານັ້ນ', isError: true);
      return;
    }

    final remainingSlots = maxHostImages - _totalImages;

    // Allow multi-select
    final pickedFiles = await _picker.pickMultiImage(
      maxWidth: 1080,
      maxHeight: 1080,
      imageQuality: 85,
    );

    if (pickedFiles.isNotEmpty) {
      // Limit to remaining slots
      final filesToAdd = pickedFiles.take(remainingSlots).toList();

      setState(() {
        for (var file in filesToAdd) {
          _pendingFiles.add(File(file.path));
        }
        
        // If no images existed and we just added some, set first new one as default
        if (_hostImages.isEmpty && _pendingFiles.isNotEmpty && _defaultIndex == 0) {
          _defaultIndex = 0;
        }
      });

      if (pickedFiles.length > remainingSlots) {
        _showSnackBar(
          'ເລືອກໄດ້ພຽງ $remainingSlots ຮູບ (ສູງສຸດ $maxHostImages)',
          isError: true,
        );
      }
    }
  }

  void _setAsDefault(int index) {
    setState(() {
      _defaultIndex = index;
    });
  }

  void _removeExistingImage(int index) async {
    if (index < 0 || index >= _hostImages.length) return;

    final image = _hostImages[index];
    
    // Confirm deletion
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('ລຶບຮູບ?'),
        content: const Text('ທ່ານແນ່ໃຈບໍ່ວ່າຕ້ອງການລຶບຮູບນີ້?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('ຍົກເລີກ'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('ລຶບ'),
          ),
        ],
      ),
    );

    if (confirm != true || _brandId == null) return;

    try {
      await _repository.deleteHostImage(_brandId!, image.id);
      
      setState(() {
        _hostImages.removeAt(index);
        // Adjust default index if needed
        if (_defaultIndex >= _hostImages.length + _pendingFiles.length) {
          _defaultIndex = (_hostImages.length + _pendingFiles.length) > 0 ? 0 : 0;
        }
      });

      _showSnackBar('ລຶບຮູບສຳເລັດແລ້ວ');
    } catch (e) {
      _showSnackBar('ລຶບລົ້ມເຫຼວ: ${e.toString()}', isError: true);
    }
  }

  void _removePendingFile(int pendingIndex) {
    setState(() {
      _pendingFiles.removeAt(pendingIndex);
      
      // Adjust default index if it was pointing to this or later file
      final actualIndex = _hostImages.length + pendingIndex;
      if (_defaultIndex == actualIndex) {
        _defaultIndex = 0;
      } else if (_defaultIndex > actualIndex) {
        _defaultIndex--;
      }
    });
  }

  Future<void> _saveChanges() async {
    if (_brandId == null || _pendingFiles.isEmpty) return;

    setState(() => _isSaving = true);

    try {
      final dio = DioClient().dio;
      
      // Prepare multipart form
      final formData = FormData();

      for (var file in _pendingFiles) {
        formData.files.add(MapEntry(
          'images',
          await MultipartFile.fromFile(
            file.path,
            filename: 'host_${DateTime.now().millisecondsSinceEpoch}.jpg',
          ),
        ));
      }

      // Calculate default_index relative to new uploads
      int defaultInNewFiles = 0;
      if (_defaultIndex >= _hostImages.length) {
        defaultInNewFiles = _defaultIndex - _hostImages.length;
      }
      formData.fields.add(MapEntry('default_index', defaultInNewFiles.toString()));

      await dio.post(
        '/brands/$_brandId/host-images/upload-multiple',
        data: formData,
      );

      // Clear pending files and reload
      setState(() {
        _pendingFiles.clear();
        _hasAddedImages = true; // Mark that images were added successfully
      });
      
      await _loadHostImages();
      
      _showSnackBar('ບັນທຶກຮູບສຳເລັດແລ້ວ');
    } on DioException catch (e) {
      _showSnackBar(
        e.response?.data?['error'] ?? 'ບັນທຶກລົ້ມເຫຼວ',
        isError: true,
      );
    } finally {
      setState(() => _isSaving = false);
    }
  }

  Future<void> _updateDefaultOnServer(int index) async {
    if (_brandId == null || index >= _hostImages.length) return;

    final image = _hostImages[index];
    
    try {
      await _repository.setDefaultHostImage(_brandId!, image.id);
      await _loadHostImages();
      _showSnackBar('ຕັ້ງເປັນຮູບຫຼັກແລ້ວ');
    } catch (e) {
      _showSnackBar('ລົ້ມເຫຼວ: ${e.toString()}', isError: true);
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppColors.error : AppColors.success,
      ),
    );
  }

  void _showImageGuidance() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Icon(Icons.lightbulb, color: Colors.amber[600]),
                const SizedBox(width: 8),
                Text('ຄຳແນະນຳຮູບພິທີກອນ', style: AppTextStyles.h3),
              ],
            ),
            const SizedBox(height: 16),

            _buildTipItem('🧍', 'ຮູບເຕັມຕົວ - ຢືນ, ຖືສິນຄ້າ'),
            _buildTipItem('🧏‍♀️', 'ຮູບເຄິ່ງຕົວ - ຈາກແອວຂຶ້ນ (ສະໄຕລ໌ໄລຟ໌)'),
            _buildTipItem('😊', 'ຮູບໜ້າໃກ້ - ສະແດງອາລົມ'),
            _buildTipItem('💡', 'ແສງສະຫວ່າງດີ ເຫັນໜ້າຊັດ'),
            _buildTipItem('👔', 'ເຄື່ອງນຸ່ງເປັນທາງການ ຫຼື ຕາມແບຣນ'),
            _buildTipItem('⭐', 'ແຕະຮູບເພື່ອຕັ້ງເປັນຮູບຫຼັກ'),

            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue[50],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(Icons.auto_awesome, color: Colors.blue[700], size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'ແນະນຳ 3-5 ຮູບ ເພື່ອຜົນລັບ AI ທີ່ດີທີ່ສຸດ',
                      style: AppTextStyles.small.copyWith(color: Colors.blue[700]),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.green[50],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(Icons.savings, color: Colors.green[700], size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '💰 ຈຳນວນຮູບບໍ່ເພີ່ມຄ່າໃຊ້ຈ່າຍ AI',
                      style: AppTextStyles.small.copyWith(color: Colors.green[700]),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildTipItem(String emoji, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 16)),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: AppTextStyles.small)),
        ],
      ),
    );
  }

  /// Handle back navigation - return true if images were added
  void _handleBack() {
    // Return true if user has added images during this session, or has images now
    final hasImages = _hostImages.isNotEmpty;
    context.pop(_hasAddedImages || hasImages);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          _handleBack();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.background,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: _handleBack,
          ),
          title: const Text('ຮູບພິທີກອນ / ນາງແບບ'),
          actions: [
            TextButton.icon(
              onPressed: _showImageGuidance,
              icon: const Icon(Icons.help_outline, size: 18),
              label: const Text('Tips'),
              style: TextButton.styleFrom(foregroundColor: AppColors.primary),
            ),
          ],
        ),
        body: _buildBody(),
        bottomNavigationBar: _hasPendingChanges ? _buildSaveBar() : null,
      ),
    );
  }

  Widget _buildSaveBar() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        child: Row(
          children: [
            Expanded(
              child: Text(
                '${_pendingFiles.length} ຮູບໃໝ່ພ້ອມບັນທຶກ',
                style: AppTextStyles.bodyMedium,
              ),
            ),
            const SizedBox(width: 16),
            ElevatedButton(
              onPressed: _isSaving ? null : _saveChanges,
              child: _isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('ບັນທຶກ'),
            ),
          ],
        ),
      ),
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
            Text('ເກີດຂໍ້ຜິດພາດ', style: AppTextStyles.bodyMedium),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: _loadHostImages,
              child: const Text('ລອງໃໝ່'),
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '$_totalImages / $maxHostImages ຮູບ',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              Text(
                'ແຕະ ⭐ ເພື່ອຕັ້ງຮູບຫຼັກ',
                style: AppTextStyles.small.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Image Grid
          _buildImageGrid(),
        ],
      ),
    );
  }

  Widget _buildImageGrid() {
    final hasImages = _totalImages > 0;

    if (!hasImages) {
      // Empty state - big add button
      return GestureDetector(
        onTap: _pickImages,
        child: Container(
          width: double.infinity,
          height: 250,
          decoration: BoxDecoration(
            color: AppColors.primary.withOpacity(0.05),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppColors.primary.withOpacity(0.3),
              width: 2,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.person_add_alt_1,
                  size: 40,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'ແຕະເພື່ອເລືອກຮູບ',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'ເລືອກໄດ້ສູງສຸດ $maxHostImages ຮູບ',
                style: AppTextStyles.small.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'ແນະນຳ: ເຕັມຕົວ, ເຄິ່ງຕົວ, ໜ້າໃກ້',
                style: AppTextStyles.small.copyWith(
                  color: AppColors.textSecondary,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Grid with images
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
      ),
      itemCount: _totalImages + (_canAddMoreImages ? 1 : 0),
      itemBuilder: (context, index) {
        if (index < _hostImages.length) {
          // Existing image from server
          return _buildExistingImageTile(index);
        } else if (index < _hostImages.length + _pendingFiles.length) {
          // Pending file (not yet uploaded)
          final pendingIndex = index - _hostImages.length;
          return _buildPendingImageTile(index, pendingIndex);
        } else {
          // Add button
          return _buildAddButton();
        }
      },
    );
  }

  Widget _buildExistingImageTile(int index) {
    final image = _hostImages[index];
    final isDefault = index == _defaultIndex;

    return GestureDetector(
      onTap: () {
        _setAsDefault(index);
        _updateDefaultOnServer(index);
      },
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isDefault ? AppColors.primary : Colors.transparent,
            width: isDefault ? 3 : 0,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Image
              CachedNetworkImage(
                imageUrl: image.imageUrl,
                fit: BoxFit.cover,
                placeholder: (context, url) => Container(
                  color: AppColors.surface,
                  child: const Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
                errorWidget: (context, url, error) => Container(
                  color: AppColors.surface,
                  child: const Icon(Icons.broken_image, size: 40),
                ),
              ),

              // Default badge
              if (isDefault)
                Positioned(
                  top: 4,
                  left: 4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.star, size: 12, color: Colors.white),
                        SizedBox(width: 2),
                        Text(
                          'ຫຼັກ',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // Delete button
              Positioned(
                top: 4,
                right: 4,
                child: GestureDetector(
                  onTap: () => _removeExistingImage(index),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.red,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.close,
                      color: Colors.white,
                      size: 14,
                    ),
                  ),
                ),
              ),

              // Tap hint for non-default
              if (!isDefault)
                Positioned(
                  bottom: 4,
                  left: 4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Text(
                      'ແຕະ=ຫຼັກ',
                      style: TextStyle(color: Colors.white, fontSize: 9),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPendingImageTile(int globalIndex, int pendingIndex) {
    final file = _pendingFiles[pendingIndex];
    final isDefault = globalIndex == _defaultIndex;

    return GestureDetector(
      onTap: () => _setAsDefault(globalIndex),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isDefault ? AppColors.primary : Colors.orange.withOpacity(0.5),
            width: isDefault ? 3 : 2,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Image
              Image.file(file, fit: BoxFit.cover),

              // "New" badge
              Positioned(
                bottom: 4,
                right: 4,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.orange,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    'ໃໝ່',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),

              // Default badge
              if (isDefault)
                Positioned(
                  top: 4,
                  left: 4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.star, size: 12, color: Colors.white),
                        SizedBox(width: 2),
                        Text(
                          'ຫຼັກ',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // Delete button
              Positioned(
                top: 4,
                right: 4,
                child: GestureDetector(
                  onTap: () => _removePendingFile(pendingIndex),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.red,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.close,
                      color: Colors.white,
                      size: 14,
                    ),
                  ),
                ),
              ),

              // Tap hint for non-default
              if (!isDefault)
                Positioned(
                  bottom: 4,
                  left: 4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Text(
                      'ແຕະ=ຫຼັກ',
                      style: TextStyle(color: Colors.white, fontSize: 9),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAddButton() {
    return GestureDetector(
      onTap: _pickImages,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.grey[100],
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.grey[300]!),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add, size: 28, color: Colors.grey[600]),
            const SizedBox(height: 4),
            Text(
              'ເພີ່ມຮູບ',
              style: TextStyle(fontSize: 10, color: Colors.grey[600]),
            ),
          ],
        ),
      ),
    );
  }
}
