/// Model for host/presenter images used in AI content generation
class HostImage {
  final String id;
  final String brandId;
  final String name;
  final String imageUrl;
  final String imageType;
  final String description;
  final String gender;
  final String ageRange;
  final bool isDefault;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  HostImage({
    required this.id,
    required this.brandId,
    required this.name,
    required this.imageUrl,
    required this.imageType,
    required this.description,
    required this.gender,
    required this.ageRange,
    required this.isDefault,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
  });

  factory HostImage.fromJson(Map<String, dynamic> json) {
    return HostImage(
      id: json['id'] ?? '',
      brandId: json['brand_id'] ?? '',
      name: json['name'] ?? '',
      imageUrl: json['image_url'] ?? '',
      imageType: json['image_type'] ?? 'presenter',
      description: json['description'] ?? '',
      gender: json['gender'] ?? '',
      ageRange: json['age_range'] ?? 'adult',
      isDefault: json['is_default'] ?? false,
      isActive: json['is_active'] ?? true,
      createdAt: DateTime.tryParse(json['created_at'] ?? '') ?? DateTime.now(),
      updatedAt: DateTime.tryParse(json['updated_at'] ?? '') ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'brand_id': brandId,
      'name': name,
      'image_url': imageUrl,
      'image_type': imageType,
      'description': description,
      'gender': gender,
      'age_range': ageRange,
      'is_default': isDefault,
      'is_active': isActive,
    };
  }

  HostImage copyWith({
    String? id,
    String? brandId,
    String? name,
    String? imageUrl,
    String? imageType,
    String? description,
    String? gender,
    String? ageRange,
    bool? isDefault,
    bool? isActive,
  }) {
    return HostImage(
      id: id ?? this.id,
      brandId: brandId ?? this.brandId,
      name: name ?? this.name,
      imageUrl: imageUrl ?? this.imageUrl,
      imageType: imageType ?? this.imageType,
      description: description ?? this.description,
      gender: gender ?? this.gender,
      ageRange: ageRange ?? this.ageRange,
      isDefault: isDefault ?? this.isDefault,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
    );
  }
}

/// Template category for content generation
class TemplateCategory {
  final String id;
  final String name;
  final String nameEn;
  final String icon;
  final String description;

  TemplateCategory({
    required this.id,
    required this.name,
    required this.nameEn,
    required this.icon,
    required this.description,
  });

  factory TemplateCategory.fromJson(Map<String, dynamic> json) {
    return TemplateCategory(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      nameEn: json['name_en'] ?? '',
      icon: json['icon'] ?? '📦',
      description: json['description'] ?? '',
    );
  }
}

