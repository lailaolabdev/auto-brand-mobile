/// Model representing the brand setup status for content planning
class BrandSetupStatus {
  final bool hasProducts;
  final int productCount;
  final bool hasLogo;
  final bool hasBrandImages;
  final bool isComplete;
  final List<ProductSummary> products;

  BrandSetupStatus({
    required this.hasProducts,
    required this.productCount,
    required this.hasLogo,
    required this.hasBrandImages,
    required this.isComplete,
    required this.products,
  });

  factory BrandSetupStatus.fromJson(Map<String, dynamic> json) {
    return BrandSetupStatus(
      hasProducts: json['has_products'] as bool? ?? false,
      productCount: json['product_count'] as int? ?? 0,
      hasLogo: json['has_logo'] as bool? ?? false,
      hasBrandImages: json['has_brand_images'] as bool? ?? false,
      isComplete: json['is_complete'] as bool? ?? false,
      products: (json['products'] as List<dynamic>?)
              ?.map((e) => ProductSummary.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }

  /// Check if products setup is missing (recommended)
  bool get needsProducts => !hasProducts;

  /// Check if logo setup is missing (optional but recommended)
  bool get needsLogo => !hasLogo;

  /// Check if brand images are missing (optional)
  bool get needsBrandImages => !hasBrandImages;

  /// Check if any setup is needed
  bool get needsSetup => needsProducts || needsLogo;
}

/// Lightweight product model for selection
class ProductSummary {
  final String id;
  final String name;
  final String? imageUrl;
  final double? price;
  final String currency;
  final String? category;

  ProductSummary({
    required this.id,
    required this.name,
    this.imageUrl,
    this.price,
    required this.currency,
    this.category,
  });

  factory ProductSummary.fromJson(Map<String, dynamic> json) {
    return ProductSummary(
      id: json['id'] as String,
      name: json['name'] as String? ?? 'Unnamed Product',
      imageUrl: json['image_url'] as String?,
      price: (json['price'] as num?)?.toDouble(),
      currency: json['currency'] as String? ?? 'LAK',
      category: json['category'] as String?,
    );
  }

  bool get hasImage => imageUrl != null && imageUrl!.isNotEmpty;

  String get formattedPrice {
    if (price == null) return '';
    
    switch (currency) {
      case 'USD':
        return '\$${price!.toStringAsFixed(2)}';
      case 'LAK':
        return '₭${price!.toStringAsFixed(0).replaceAllMapped(
              RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
              (Match m) => '${m[1]},',
            )}';
      case 'THB':
        return '฿${price!.toStringAsFixed(2)}';
      default:
        return '$currency ${price!.toStringAsFixed(2)}';
    }
  }
}

