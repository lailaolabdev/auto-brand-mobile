class ProductModel {
  final String id;
  final String brandId;
  final String name;
  final String? description;
  final double price;
  final String? imageUrl;
  final List<String>? images; // Additional images (max 4, + 1 main = 5 total)
  final String? category;
  final bool isActive;
  final int? stockQuantity;
  final DateTime createdAt;
  final DateTime updatedAt;

  ProductModel({
    required this.id,
    required this.brandId,
    required this.name,
    this.description,
    required this.price,
    this.imageUrl,
    this.images,
    this.category,
    required this.isActive,
    this.stockQuantity,
    required this.createdAt,
    required this.updatedAt,
  });

  factory ProductModel.fromJson(Map<String, dynamic> json) {
    // Parse images array if present
    List<String>? imagesList;
    if (json['images'] != null) {
      if (json['images'] is List) {
        imagesList = (json['images'] as List).map((e) => e.toString()).toList();
      }
    }

    return ProductModel(
      id: json['id'] as String,
      brandId: json['brand_id'] as String,
      name: json['name'] as String? ?? '',
      description: json['description'] as String?,
      price: (json['price'] as num?)?.toDouble() ?? 0,
      imageUrl: json['image_url'] as String?,
      images: imagesList,
      category: json['category'] as String?,
      isActive: json['status'] == 'active' || (json['is_active'] as bool? ?? true),
      stockQuantity: json['stock_quantity'] as int?,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'brand_id': brandId,
      'name': name,
      'description': description,
      'price': price,
      'image_url': imageUrl,
      if (images != null && images!.isNotEmpty) 'images': images,
      'category': category,
      'status': isActive ? 'active' : 'inactive',
      'stock_quantity': stockQuantity,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  String get formattedPrice {
    return '₭${price.toStringAsFixed(0).replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]},',
        )}';
  }

  bool get hasImage => imageUrl != null && imageUrl!.isNotEmpty;
  bool get hasMultipleImages => images != null && images!.isNotEmpty;
  int get totalImageCount => (hasImage ? 1 : 0) + (images?.length ?? 0);
  bool get inStock => stockQuantity == null || stockQuantity! > 0;
  
  /// Get all image URLs (main + additional)
  List<String> get allImageUrls {
    final List<String> urls = [];
    if (imageUrl != null && imageUrl!.isNotEmpty) {
      urls.add(imageUrl!);
    }
    if (images != null) {
      urls.addAll(images!);
    }
    return urls;
  }
}
