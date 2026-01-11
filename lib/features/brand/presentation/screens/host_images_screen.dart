import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/network/dio_client.dart';
import '../../data/models/host_image_model.dart';
import '../../data/repositories/host_image_repository.dart';

class HostImagesScreen extends StatefulWidget {
  const HostImagesScreen({super.key});

  @override
  State<HostImagesScreen> createState() => _HostImagesScreenState();
}

class _HostImagesScreenState extends State<HostImagesScreen> {
  final _repository = HostImageRepository();
  final _picker = ImagePicker();
  
  List<HostImage> _hostImages = [];
  String? _brandId;
  bool _isLoading = true;
  bool _isUploading = false;
  String? _error;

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
      await _loadHostImages();
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _loadHostImages() async {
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
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _uploadHostImage() async {
    final XFile? image = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1080,
      maxHeight: 1080,
      imageQuality: 85,
    );

    if (image == null) return;

    // Show upload dialog
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => _UploadDialog(imageFile: image),
    );

    if (result == null) return;

    if (_brandId == null) return;
    
    setState(() => _isUploading = true);

    try {
      await _repository.uploadHostImage(
        brandId: _brandId!,
        imageFile: image,
        name: result['name'],
        gender: result['gender'],
        ageRange: result['age_range'],
        isDefault: result['is_default'] ?? false,
      );

      await _loadHostImages();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('ອັບໂຫຼດຮູບສຳເລັດແລ້ວ'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('ອັບໂຫຼດລົ້ມເຫຼວ: ${e.toString()}'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      setState(() => _isUploading = false);
    }
  }

  Future<void> _setAsDefault(HostImage image) async {
    if (_brandId == null) return;
    
    try {
      await _repository.setDefaultHostImage(_brandId!, image.id);
      await _loadHostImages();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('ຕັ້ງເປັນຮູບເລີ່ມຕົ້ນແລ້ວ'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('ລົ້ມເຫຼວ: ${e.toString()}'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  Future<void> _deleteImage(HostImage image) async {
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
      await _loadHostImages();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('ລຶບຮູບສຳເລັດແລ້ວ'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('ລຶບລົ້ມເຫຼວ: ${e.toString()}'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: const Text('ຮູບພິທີກອນ / ນາງແບບ'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _isUploading ? null : _uploadHostImage,
        backgroundColor: AppColors.primary,
        icon: _isUploading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.add_a_photo),
        label: Text(_isUploading ? 'ກຳລັງອັບໂຫຼດ...' : 'ເພີ່ມຮູບໃໝ່'),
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

    if (_hostImages.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.person_add_alt_1,
                  size: 60,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'ຍັງບໍ່ມີຮູບພິທີກອນ',
                style: AppTextStyles.h3,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                'ອັບໂຫຼດຮູບພິທີກອນ ຫຼື ນາງແບບເພື່ອໃຊ້ໃນການສ້າງເນື້ອຫາ AI ທີ່ເບິ່ງຈິງຂຶ້ນ',
                style: AppTextStyles.body.copyWith(
                  color: AppColors.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),
              ElevatedButton.icon(
                onPressed: _uploadHostImage,
                icon: const Icon(Icons.add_a_photo),
                label: const Text('ອັບໂຫຼດຮູບທຳອິດ'),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadHostImages,
      child: GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          childAspectRatio: 0.75,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
        ),
        itemCount: _hostImages.length,
        itemBuilder: (context, index) {
          final image = _hostImages[index];
          return _buildImageCard(image);
        },
      ),
    );
  }

  Widget _buildImageCard(HostImage image) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Image
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                CachedNetworkImage(
                  imageUrl: image.imageUrl,
                  fit: BoxFit.cover,
                  placeholder: (context, url) => Container(
                    color: AppColors.surface,
                    child: const Center(child: CircularProgressIndicator()),
                  ),
                  errorWidget: (context, url, error) => Container(
                    color: AppColors.surface,
                    child: const Icon(Icons.broken_image, size: 40),
                  ),
                ),
                if (image.isDefault)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.success,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'ເລີ່ມຕົ້ນ',
                        style: AppTextStyles.small.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Info and actions
          Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  image.name.isNotEmpty ? image.name : 'ພິທີກອນ',
                  style: AppTextStyles.bodyMedium.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    if (image.gender.isNotEmpty)
                      Text(
                        image.gender == 'male' ? '👨' : '👩',
                        style: const TextStyle(fontSize: 14),
                      ),
                    const SizedBox(width: 4),
                    Text(
                      _getAgeRangeLabel(image.ageRange),
                      style: AppTextStyles.small.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (!image.isDefault)
                      IconButton(
                        onPressed: () => _setAsDefault(image),
                        icon: const Icon(Icons.star_border, size: 20),
                        tooltip: 'ຕັ້ງເປັນເລີ່ມຕົ້ນ',
                        visualDensity: VisualDensity.compact,
                      ),
                    IconButton(
                      onPressed: () => _deleteImage(image),
                      icon: Icon(Icons.delete_outline, size: 20, color: AppColors.error),
                      tooltip: 'ລຶບ',
                      visualDensity: VisualDensity.compact,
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

  String _getAgeRangeLabel(String ageRange) {
    switch (ageRange) {
      case 'young':
        return 'ໄວໜຸ່ມ';
      case 'adult':
        return 'ຜູ້ໃຫຍ່';
      case 'middle-aged':
        return 'ກາງຄົນ';
      default:
        return ageRange;
    }
  }
}

// Upload dialog for collecting host image metadata
class _UploadDialog extends StatefulWidget {
  final XFile imageFile;

  const _UploadDialog({required this.imageFile});

  @override
  State<_UploadDialog> createState() => _UploadDialogState();
}

class _UploadDialogState extends State<_UploadDialog> {
  final _nameController = TextEditingController();
  String _gender = '';
  String _ageRange = 'adult';
  bool _isDefault = false;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('ຂໍ້ມູນພິທີກອນ'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Preview image
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                widget.imageFile.path,
                height: 150,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(
                  height: 150,
                  color: AppColors.surface,
                  child: const Icon(Icons.image, size: 40),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Name field
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'ຊື່ (ບໍ່ບັງຄັບ)',
                hintText: 'ເຊັ່ນ: ນ້ອງແນນ',
              ),
            ),
            const SizedBox(height: 16),

            // Gender selection
            Text('ເພດ', style: AppTextStyles.bodyMedium),
            const SizedBox(height: 8),
            Row(
              children: [
                ChoiceChip(
                  label: const Text('👩 ຍິງ'),
                  selected: _gender == 'female',
                  onSelected: (selected) {
                    setState(() => _gender = selected ? 'female' : '');
                  },
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('👨 ຊາຍ'),
                  selected: _gender == 'male',
                  onSelected: (selected) {
                    setState(() => _gender = selected ? 'male' : '');
                  },
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Age range selection
            Text('ຊ່ວງອາຍຸ', style: AppTextStyles.bodyMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('ໄວໜຸ່ມ'),
                  selected: _ageRange == 'young',
                  onSelected: (selected) {
                    setState(() => _ageRange = selected ? 'young' : 'adult');
                  },
                ),
                ChoiceChip(
                  label: const Text('ຜູ້ໃຫຍ່'),
                  selected: _ageRange == 'adult',
                  onSelected: (selected) {
                    setState(() => _ageRange = selected ? 'adult' : 'young');
                  },
                ),
                ChoiceChip(
                  label: const Text('ກາງຄົນ'),
                  selected: _ageRange == 'middle-aged',
                  onSelected: (selected) {
                    setState(() => _ageRange = selected ? 'middle-aged' : 'adult');
                  },
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Default checkbox
            CheckboxListTile(
              value: _isDefault,
              onChanged: (value) {
                setState(() => _isDefault = value ?? false);
              },
              title: const Text('ຕັ້ງເປັນຮູບເລີ່ມຕົ້ນ'),
              subtitle: const Text('ໃຊ້ຮູບນີ້ສຳລັບການສ້າງເນື້ອຫາ'),
              contentPadding: EdgeInsets.zero,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('ຍົກເລີກ'),
        ),
        ElevatedButton(
          onPressed: () {
            Navigator.pop(context, {
              'name': _nameController.text,
              'gender': _gender,
              'age_range': _ageRange,
              'is_default': _isDefault,
            });
          },
          child: const Text('ອັບໂຫຼດ'),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }
}

