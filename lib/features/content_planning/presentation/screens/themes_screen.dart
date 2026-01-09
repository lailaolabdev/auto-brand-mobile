import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/constants/themes_data.dart';

class ThemesScreen extends StatefulWidget {
  final List<String> selectedProductIds;
  final List<String> goals;

  const ThemesScreen({
    super.key,
    this.selectedProductIds = const [],
    required this.goals,
  });

  @override
  State<ThemesScreen> createState() => _ThemesScreenState();
}

class _ThemesScreenState extends State<ThemesScreen> {
  final List<String> _selectedThemes = [];

  @override
  void initState() {
    super.initState();
    // Pre-select suggested themes based on goals
    _preselectSuggestedThemes();
  }

  void _preselectSuggestedThemes() {
    // If has products, suggest product_highlights
    if (widget.selectedProductIds.isNotEmpty) {
      _selectedThemes.add('product_highlights');
    }
    
    // Based on goals, suggest relevant themes
    if (widget.goals.contains('brand_awareness')) {
      _selectedThemes.add('brand_story');
    }
    if (widget.goals.contains('engagement')) {
      _selectedThemes.add('behind_scenes');
    }
  }

  void _toggleTheme(String themeId) {
    setState(() {
      if (_selectedThemes.contains(themeId)) {
        _selectedThemes.remove(themeId);
      } else {
        _selectedThemes.add(themeId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    // Separate into suggested and other themes
    final suggestedThemes = contentThemes.where((t) => 
      _selectedThemes.contains(t.id) || _isSuggestedTheme(t.id)).toList();
    final otherThemes = contentThemes.where((t) => 
      !_isSuggestedTheme(t.id)).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: const Text('Content Themes'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: _buildProgressBar(2, 4),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text(
                  'What type of content?',
                  style: AppTextStyles.h2,
                ),
                const SizedBox(height: 8),
                Text(
                  'Select content themes for your posts',
                  style: AppTextStyles.body.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 24),

                // Suggested themes section
                if (suggestedThemes.isNotEmpty) ...[
                  Row(
                    children: [
                      Icon(Icons.auto_awesome, size: 16, color: AppColors.primary),
                      const SizedBox(width: 8),
                      Text(
                        'Suggested for you',
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: suggestedThemes.map((theme) {
                      final isSelected = _selectedThemes.contains(theme.id);
                      return _buildThemeChip(theme, isSelected, isSuggested: true);
                    }).toList(),
                  ),
                  const SizedBox(height: 24),
                ],

                // Other themes section
                if (otherThemes.isNotEmpty) ...[
                  Text(
                    'More themes',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: otherThemes.map((theme) {
                      final isSelected = _selectedThemes.contains(theme.id);
                      return _buildThemeChip(theme, isSelected);
                    }).toList(),
                  ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(24),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _selectedThemes.isNotEmpty
                    ? () {
                        context.push(
                          '/content-planning/timing',
                          extra: {
                            'selectedProductIds': widget.selectedProductIds,
                            'goals': widget.goals,
                            'themes': _selectedThemes,
                          },
                        );
                      }
                    : null,
                child: Text(
                  _selectedThemes.isEmpty
                      ? 'Select at least 1 theme'
                      : 'Continue →',
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  bool _isSuggestedTheme(String themeId) {
    // Suggest themes based on selected products and goals
    if (widget.selectedProductIds.isNotEmpty && themeId == 'product_highlights') {
      return true;
    }
    if (widget.goals.contains('brand_awareness') && themeId == 'brand_story') {
      return true;
    }
    if (widget.goals.contains('engagement') && themeId == 'behind_scenes') {
      return true;
    }
    return false;
  }

  Widget _buildThemeChip(ContentTheme theme, bool isSelected, {bool isSuggested = false}) {
    return InkWell(
      onTap: () => _toggleTheme(theme.id),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected 
              ? AppColors.primary.withOpacity(0.1) 
              : AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected 
                ? AppColors.primary 
                : isSuggested 
                    ? AppColors.primary.withOpacity(0.3) 
                    : AppColors.divider,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              theme.icon,
              style: const TextStyle(fontSize: 18),
            ),
            const SizedBox(width: 8),
            Text(
              theme.title,
              style: AppTextStyles.body.copyWith(
                color: isSelected ? AppColors.primary : AppColors.textPrimary,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
            if (isSelected) ...[
              const SizedBox(width: 6),
              Icon(
                Icons.check_circle,
                size: 16,
                color: AppColors.primary,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildProgressBar(int current, int total) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        children: List.generate(total, (index) {
          final isCompleted = index < current;
          final isCurrent = index == current - 1;
          return Expanded(
            child: Container(
              margin: EdgeInsets.only(right: index < total - 1 ? 8 : 0),
              height: 4,
              decoration: BoxDecoration(
                color: isCompleted || isCurrent 
                    ? AppColors.primary 
                    : AppColors.divider,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          );
        }),
      ),
    );
  }
}
