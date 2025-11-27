class ContentPackage {
  final String id;
  final String name;
  final String icon;
  final int durationDays;
  final int postsCount;
  final String description;
  final String price;
  final double? originalPrice;
  final bool isFree;
  final bool isPopular;
  final bool isBestValue;
  final List<String> features;

  const ContentPackage({
    required this.id,
    required this.name,
    required this.icon,
    required this.durationDays,
    required this.postsCount,
    required this.description,
    required this.price,
    this.originalPrice,
    this.isFree = false,
    this.isPopular = false,
    this.isBestValue = false,
    required this.features,
  });

  String get savingsPercent {
    if (originalPrice == null) return '';
    final savings =
        ((originalPrice! - double.parse(price.replaceAll('\$', ''))) /
                originalPrice! *
                100)
            .round();
    return 'Save $savings%';
  }
}

final List<ContentPackage> contentPackages = [
  const ContentPackage(
    id: '7_days',
    name: 'Starter',
    icon: '🌟',
    durationDays: 7,
    postsCount: 7,
    description: 'Perfect for getting started',
    price: 'FREE',
    isFree: true,
    features: [
      '7 AI-generated posts',
      '1 week of content',
      'Basic themes',
      'Automated scheduling',
    ],
  ),
  const ContentPackage(
    id: '1_month',
    name: 'Growth',
    icon: '⭐',
    durationDays: 30,
    postsCount: 30,
    description: 'Build consistent presence',
    price: '\$29',
    isPopular: true,
    features: [
      '30 AI-generated posts',
      '1 month of content',
      'All themes included',
      'Automated scheduling',
      'Analytics dashboard',
      'Priority support',
    ],
  ),
  const ContentPackage(
    id: '3_months',
    name: 'Pro',
    icon: '🚀',
    durationDays: 90,
    postsCount: 90,
    description: 'Serious growth strategy',
    price: '\$79',
    originalPrice: 87.0,
    features: [
      '90 AI-generated posts',
      '3 months of content',
      'All themes included',
      'Automated scheduling',
      'Advanced analytics',
      'Priority support',
      'Content calendar export',
    ],
  ),
  const ContentPackage(
    id: '6_months',
    name: 'Enterprise',
    icon: '💎',
    durationDays: 180,
    postsCount: 180,
    description: 'Maximum impact & ROI',
    price: '\$149',
    originalPrice: 174.0,
    isBestValue: true,
    features: [
      '180 AI-generated posts',
      '6 months of content',
      'All themes included',
      'Automated scheduling',
      'Advanced analytics',
      'Dedicated support',
      'Content calendar export',
      'Brand strategy session',
    ],
  ),
];
