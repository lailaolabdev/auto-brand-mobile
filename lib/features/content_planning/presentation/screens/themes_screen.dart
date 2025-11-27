import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/constants/themes_data.dart';

class ThemesScreen extends StatefulWidget {
  final List<String> goals;

  const ThemesScreen({super.key, required this.goals});

  @override
  State<ThemesScreen> createState() => _ThemesScreenState();
}

class _ThemesScreenState extends State<ThemesScreen> {
  final List<String> _selectedThemes = [];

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
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: const Text('Content Themes'),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text(
                  'What type of content do you want?',
                  style: AppTextStyles.h2,
                ),
                const SizedBox(height: 8),
                Text(
                  'Select at least 2 themes',
                  style: AppTextStyles.body.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 24),
                ...contentThemes.map((theme) {
                  final isSelected = _selectedThemes.contains(theme.id);
                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: CheckboxListTile(
                      value: isSelected,
                      onChanged: (value) => _toggleTheme(theme.id),
                      title: Row(
                        children: [
                          Text(theme.icon,
                              style: const TextStyle(fontSize: 24)),
                          const SizedBox(width: 12),
                          Text(theme.title, style: AppTextStyles.bodyMedium),
                        ],
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(left: 36),
                        child: Text(
                          theme.description,
                          style: AppTextStyles.small.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      activeColor: AppColors.primary,
                      contentPadding: const EdgeInsets.all(16),
                    ),
                  );
                }),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(24),
            child: ElevatedButton(
              onPressed: _selectedThemes.length >= 2
                  ? () {
                      context.push(
                        '/content-planning/audience',
                        extra: {
                          'goals': widget.goals,
                          'themes': _selectedThemes,
                        },
                      );
                    }
                  : null,
              child: Text(
                _selectedThemes.isEmpty
                    ? 'Select at least 2 themes'
                    : 'Continue (${_selectedThemes.length} selected)',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
