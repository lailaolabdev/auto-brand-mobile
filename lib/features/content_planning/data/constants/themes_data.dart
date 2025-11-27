class ContentTheme {
  final String id;
  final String title;
  final String description;
  final String icon;

  const ContentTheme({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
  });
}

final List<ContentTheme> contentThemes = [
  const ContentTheme(
    id: 'product_highlights',
    title: 'Product Highlights',
    description: 'Showcase your products and services',
    icon: '✨',
  ),
  const ContentTheme(
    id: 'brand_story',
    title: 'Brand Story',
    description: 'Share your journey and values',
    icon: '📖',
  ),
  const ContentTheme(
    id: 'customer_stories',
    title: 'Customer Testimonials',
    description: 'Feature happy customer experiences',
    icon: '⭐',
  ),
  const ContentTheme(
    id: 'behind_scenes',
    title: 'Behind-the-Scenes',
    description: 'Show how you work and create',
    icon: '🎬',
  ),
  const ContentTheme(
    id: 'tips_tutorials',
    title: 'Tips & Tutorials',
    description: 'Educate with helpful how-tos',
    icon: '💡',
  ),
  const ContentTheme(
    id: 'special_offers',
    title: 'Special Offers',
    description: 'Promote deals and discounts',
    icon: '🎁',
  ),
  const ContentTheme(
    id: 'events_news',
    title: 'Events & News',
    description: 'Share updates and announcements',
    icon: '📣',
  ),
  const ContentTheme(
    id: 'industry_insights',
    title: 'Industry Insights',
    description: 'Share trends and expertise',
    icon: '📊',
  ),
];
