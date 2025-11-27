class BusinessGoal {
  final String id;
  final String title;
  final String description;
  final String icon;

  const BusinessGoal({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
  });
}

final List<BusinessGoal> businessGoals = [
  const BusinessGoal(
    id: 'increase_awareness',
    title: 'Increase Brand Awareness',
    description: 'Get your brand known to more people',
    icon: '📈',
  ),
  const BusinessGoal(
    id: 'drive_sales',
    title: 'Drive More Sales',
    description: 'Convert followers into customers',
    icon: '💰',
  ),
  const BusinessGoal(
    id: 'engage_community',
    title: 'Engage Community',
    description: 'Build relationships with your audience',
    icon: '👥',
  ),
  const BusinessGoal(
    id: 'launch_products',
    title: 'Launch New Products',
    description: 'Introduce new offerings to market',
    icon: '🚀',
  ),
  const BusinessGoal(
    id: 'educate_audience',
    title: 'Educate Audience',
    description: 'Share knowledge and build trust',
    icon: '📚',
  ),
  const BusinessGoal(
    id: 'build_authority',
    title: 'Build Authority',
    description: 'Establish yourself as an industry expert',
    icon: '🎯',
  ),
];
