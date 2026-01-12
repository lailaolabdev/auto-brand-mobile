import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../shared/widgets/app_snackbar.dart';
import '../../data/models/product_model.dart';

/// Maximum number of images allowed per product
const int maxProductImages = 5;

class ProductEditScreen extends StatefulWidget {
  final String? productId;

  const ProductEditScreen({super.key, this.productId});

  @override
  State<ProductEditScreen> createState() => _ProductEditScreenState();
}

class _ProductEditScreenState extends State<ProductEditScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _priceController = TextEditingController();
  final _categoryController = TextEditingController();
  final _stockController = TextEditingController();

  bool _isLoading = false;
  bool _isSaving = false;
  bool _isUploading = false;
  bool _isActive = true;
  
  // Simplified image management
  List<ProductImage> _images = [];
  int _mainImageIndex = 0; // Index of main image in _images list

  bool get _isEditing => widget.productId != null;
  int get _totalImages => _images.length;
  bool get _canAddMoreImages => _totalImages < maxProductImages;

  @override
  void initState() {
    super.initState();
    if (_isEditing) {
      _loadProduct();
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _categoryController.dispose();
    _stockController.dispose();
    super.dispose();
  }

  Future<void> _loadProduct() async {
    setState(() => _isLoading = true);
    try {
      final dio = DioClient().dio;
      final response = await dio.get('/products/${widget.productId}');

      if (response.data != null) {
        final product = ProductModel.fromJson(response.data);
        setState(() {
          _nameController.text = product.name;
          _descriptionController.text = product.description ?? '';
          _priceController.text = product.price.toString();
          _categoryController.text = product.category ?? '';
          _stockController.text = product.stockQuantity?.toString() ?? '';
          _isActive = product.isActive;
          
          // Load existing images
          _images.clear();
          if (product.imageUrl != null && product.imageUrl!.isNotEmpty) {
            _images.add(ProductImage(url: product.imageUrl!, isMain: true));
            _mainImageIndex = 0;
          }
          if (product.images != null) {
            for (var url in product.images!) {
              _images.add(ProductImage(url: url, isMain: false));
            }
          }
        });
      }
    } on DioException catch (e) {
      print('ERROR - Loading product: $e');
      if (mounted) {
        AppSnackBar.showError(
            context, e.response?.data['error'] ?? 'Failed to load product');
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _pickImages() async {
    if (!_canAddMoreImages) {
      AppSnackBar.showError(context, 'ສູງສຸດ $maxProductImages ຮູບເທົ່ານັ້ນ');
      return;
    }

    final picker = ImagePicker();
    final remainingSlots = maxProductImages - _totalImages;
    
    // Allow multi-select
    final pickedFiles = await picker.pickMultiImage(
      maxWidth: 1080,
      maxHeight: 1080,
      imageQuality: 85,
    );

    if (pickedFiles.isNotEmpty) {
      // Limit to remaining slots
      final filesToAdd = pickedFiles.take(remainingSlots).toList();
      
      setState(() {
        for (var file in filesToAdd) {
          _images.add(ProductImage(file: File(file.path), isMain: _images.isEmpty));
        }
        // Ensure first image is main if we just added images
        if (_images.isNotEmpty && !_images.any((img) => img.isMain)) {
          _images[0].isMain = true;
          _mainImageIndex = 0;
        }
      });

      if (pickedFiles.length > remainingSlots) {
        AppSnackBar.showError(
          context, 
          'ເລືອກໄດ້ພຽງ $remainingSlots ຮູບ (ສູງສຸດ $maxProductImages)'
        );
      }
    }
  }

  void _setAsMainImage(int index) {
    if (index < 0 || index >= _images.length) return;
    
    setState(() {
      for (int i = 0; i < _images.length; i++) {
        _images[i].isMain = (i == index);
      }
      _mainImageIndex = index;
    });
  }

  void _removeImage(int index) {
    if (index < 0 || index >= _images.length) return;
    
    setState(() {
      final wasMain = _images[index].isMain;
      _images.removeAt(index);
      
      // If removed main image, set first image as main
      if (wasMain && _images.isNotEmpty) {
        _images[0].isMain = true;
        _mainImageIndex = 0;
      }
      
      // Update main index if needed
      if (_mainImageIndex >= _images.length) {
        _mainImageIndex = _images.isEmpty ? 0 : _images.length - 1;
      }
    });
  }

  Future<Map<String, dynamic>?> _uploadImages() async {
    // Check if there are new files to upload
    final newImages = _images.where((img) => img.file != null).toList();
    if (newImages.isEmpty) {
      // No new images to upload, return existing URLs
      return _buildExistingImageData();
    }

    setState(() => _isUploading = true);

    try {
      final dio = DioClient().dio;
      
      // Prepare multipart form
      final formData = FormData();
      
      for (var image in newImages) {
        if (image.file != null) {
          formData.files.add(MapEntry(
            'images',
            await MultipartFile.fromFile(
              image.file!.path,
              filename: 'product_${DateTime.now().millisecondsSinceEpoch}.jpg',
            ),
          ));
        }
      }

      // Calculate main_index for new uploads
      int mainIndexInNewFiles = 0;
      for (int i = 0; i < _images.length; i++) {
        if (_images[i].isMain && _images[i].file != null) {
          // Count how many new files come before this one
          mainIndexInNewFiles = newImages.indexOf(_images[i]);
          break;
        }
      }
      formData.fields.add(MapEntry('main_index', mainIndexInNewFiles.toString()));

      final response = await dio.post(
        '/brands/current/products/upload-images',
        data: formData,
      );

      if (response.data != null) {
        return response.data as Map<String, dynamic>;
      }
      return null;
    } on DioException catch (e) {
      print('ERROR - Uploading images: $e');
      if (mounted) {
        AppSnackBar.showError(
          context, 
          e.response?.data['error'] ?? 'ອັບໂຫຼດຮູບບໍ່ສຳເລັດ'
        );
      }
      return null;
    } finally {
      if (mounted) {
        setState(() => _isUploading = false);
      }
    }
  }

  Map<String, dynamic> _buildExistingImageData() {
    String? mainImageUrl;
    List<String> additionalImages = [];

    for (var image in _images) {
      if (image.url != null) {
        if (image.isMain) {
          mainImageUrl = image.url;
        } else {
          additionalImages.add(image.url!);
        }
      }
    }

    return {
      'main_image_url': mainImageUrl,
      'additional_images': additionalImages,
    };
  }

  Future<void> _saveProduct() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      // First, upload any new images
      String? mainImageUrl;
      List<String> additionalImages = [];

      final hasNewImages = _images.any((img) => img.file != null);
      
      if (hasNewImages) {
        final uploadResult = await _uploadImages();
        if (uploadResult != null) {
          mainImageUrl = uploadResult['main_image_url'] as String?;
          final additionalList = uploadResult['additional_images'];
          if (additionalList is List) {
            additionalImages = additionalList.map((e) => e.toString()).toList();
          }
          
          // Merge with existing URLs that weren't re-uploaded
          for (var image in _images) {
            if (image.url != null && image.file == null) {
              if (image.isMain && mainImageUrl == null) {
                mainImageUrl = image.url;
              } else if (!image.isMain) {
                additionalImages.add(image.url!);
              }
            }
          }
        }
      } else {
        // No new images, use existing URLs
        final existingData = _buildExistingImageData();
        mainImageUrl = existingData['main_image_url'] as String?;
        additionalImages = (existingData['additional_images'] as List<String>?) ?? [];
      }

      // Build product data
      final dio = DioClient().dio;
      final data = {
        'name': _nameController.text.trim(),
        'description': _descriptionController.text.trim(),
        'price': double.tryParse(_priceController.text) ?? 0,
        'category': _categoryController.text.trim(),
        'status': _isActive ? 'active' : 'inactive',
        if (mainImageUrl != null) 'image_url': mainImageUrl,
        if (additionalImages.isNotEmpty) 'images': additionalImages,
        if (_stockController.text.isNotEmpty)
          'stock_quantity': int.tryParse(_stockController.text),
      };

      if (_isEditing) {
        await dio.put('/products/${widget.productId}', data: data);
      } else {
        await dio.post('/brands/current/products', data: data);
      }

      if (mounted) {
        AppSnackBar.showSuccess(
            context, _isEditing ? 'ອັບເດດສິນຄ້າສຳເລັດ' : 'ເພີ່ມສິນຄ້າສຳເລັດ');
        context.pop(true);
      }
    } on DioException catch (e) {
      print('ERROR - Saving product: $e');
      if (mounted) {
        AppSnackBar.showError(
            context, e.response?.data['error'] ?? 'ບັນທຶກບໍ່ສຳເລັດ');
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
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
                Text('ຄຳແນະນຳຮູບສິນຄ້າ', style: AppTextStyles.h3),
              ],
            ),
            const SizedBox(height: 16),
            
            _buildTipItem('📸', 'ແນະນຳ 3-5 ຮູບ ເພື່ອຜົນລັບ AI ທີ່ດີທີ່ສຸດ'),
            _buildTipItem('🎯', 'ຮູບໜ້າ, ຮູບຂ້າງ, ຮູບລາຍລະອຽດ'),
            _buildTipItem('💡', 'ແສງສະຫວ່າງດີ, ພື້ນຫຼັງສະອາດ'),
            _buildTipItem('📐', 'ສິນຄ້າຢູ່ກາງຮູບ'),
            _buildTipItem('⭐', 'ແຕະຮູບເພື່ອຕັ້ງເປັນຮູບຫຼັກ'),
            
            const SizedBox(height: 16),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: Text(_isEditing ? 'Edit Product' : 'New Product'),
        actions: [
          TextButton(
            onPressed: (_isSaving || _isUploading) ? null : _saveProduct,
            child: (_isSaving || _isUploading)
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
                    // Product Images Section
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Product Images',
                          style: AppTextStyles.bodyMedium.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: _showImageGuidance,
                          icon: const Icon(Icons.help_outline, size: 18),
                          label: const Text('Tips'),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$_totalImages / $maxProductImages images • ແຕະ ⭐ ເພື່ອຕັ້ງຮູບຫຼັກ',
                      style: AppTextStyles.small.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Image Grid
                    _buildImageGrid(),
                    
                    const SizedBox(height: 32),

                    // Product Name
                    Text('Product Name *', style: AppTextStyles.bodyMedium),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _nameController,
                      decoration: InputDecoration(
                        hintText: 'Enter product name',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Product name is required';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 24),

                    // Description
                    Text('Description', style: AppTextStyles.bodyMedium),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _descriptionController,
                      decoration: InputDecoration(
                        hintText: 'Enter product description',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      maxLines: 3,
                    ),
                    const SizedBox(height: 24),

                    // Price
                    Text('Price (KIP) *', style: AppTextStyles.bodyMedium),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _priceController,
                      decoration: InputDecoration(
                        hintText: '0',
                        prefixText: '₭ ',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      keyboardType: TextInputType.number,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Price is required';
                        }
                        final price = double.tryParse(value);
                        if (price == null || price < 0) {
                          return 'Enter a valid price';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 24),

                    // Category
                    Text('Category', style: AppTextStyles.bodyMedium),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _categoryController,
                      decoration: InputDecoration(
                        hintText: 'e.g., Beverages, Bakery',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Stock
                    Text('Stock Quantity', style: AppTextStyles.bodyMedium),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _stockController,
                      decoration: InputDecoration(
                        hintText: 'Leave empty for unlimited',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 24),

                    // Active Toggle
                    Card(
                      child: SwitchListTile(
                        title: const Text('Active'),
                        subtitle: Text(
                          _isActive
                              ? 'Product is visible and can be sold'
                              : 'Product is hidden from customers',
                          style: AppTextStyles.small,
                        ),
                        value: _isActive,
                        onChanged: (value) {
                          setState(() => _isActive = value);
                        },
                      ),
                    ),
                    const SizedBox(height: 32),

                    // Save Button
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: (_isSaving || _isUploading) ? null : _saveProduct,
                        child: (_isSaving || _isUploading)
                            ? Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Text(_isUploading ? 'Uploading...' : 'Saving...'),
                                ],
                              )
                            : Text(_isEditing
                                ? 'Update Product'
                                : 'Create Product'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildImageGrid() {
    return Column(
      children: [
        // Images Grid
        if (_images.isNotEmpty)
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
            ),
            itemCount: _images.length + (_canAddMoreImages ? 1 : 0),
            itemBuilder: (context, index) {
              if (index < _images.length) {
                return _buildImageTile(index);
              } else {
                return _buildAddImageButton();
              }
            },
          )
        else
          // Empty state - big add button
          GestureDetector(
            onTap: _pickImages,
            child: Container(
              width: double.infinity,
              height: 200,
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.05),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.primary.withOpacity(0.3),
                  width: 2,
                  style: BorderStyle.solid,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.add_photo_alternate,
                    size: 48,
                    color: AppColors.primary,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'ແຕະເພື່ອເລືອກຮູບ',
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'ເລືອກໄດ້ສູງສຸດ $maxProductImages ຮູບ',
                    style: AppTextStyles.small.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'ແນະນຳ: ຮູບໜ້າ, ຮູບຂ້າງ, ຮູບລາຍລະອຽດ',
                    style: AppTextStyles.small.copyWith(
                      color: AppColors.textSecondary,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildImageTile(int index) {
    final image = _images[index];
    final isMain = image.isMain;

    return GestureDetector(
      onTap: () => _setAsMainImage(index),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isMain ? AppColors.primary : Colors.transparent,
            width: isMain ? 3 : 0,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Image
              image.file != null
                  ? Image.file(image.file!, fit: BoxFit.cover)
                  : Image.network(image.url!, fit: BoxFit.cover),
              
              // Main badge
              if (isMain)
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
                  onTap: () => _removeImage(index),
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

              // Tap hint for non-main images
              if (!isMain)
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
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAddImageButton() {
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
              style: TextStyle(
                fontSize: 10,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Model class for product images (can be file or URL)
class ProductImage {
  File? file;
  String? url;
  bool isMain;

  ProductImage({this.file, this.url, this.isMain = false});
}
