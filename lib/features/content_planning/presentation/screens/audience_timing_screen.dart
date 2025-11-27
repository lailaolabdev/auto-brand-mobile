import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';

class AudienceTimingScreen extends StatefulWidget {
  final List<String> goals;
  final List<String> themes;

  const AudienceTimingScreen({
    super.key,
    required this.goals,
    required this.themes,
  });

  @override
  State<AudienceTimingScreen> createState() => _AudienceTimingScreenState();
}

class _AudienceTimingScreenState extends State<AudienceTimingScreen> {
  final _audienceController = TextEditingController();
  final List<String> _selectedTimes = [];

  final List<Map<String, String>> _timingOptions = [
    {'id': '09:00', 'label': 'Morning', 'time': '9:00 AM'},
    {'id': '12:00', 'label': 'Midday', 'time': '12:00 PM'},
    {'id': '15:00', 'label': 'Afternoon', 'time': '3:00 PM'},
    {'id': '18:00', 'label': 'Evening', 'time': '6:00 PM'},
    {'id': '21:00', 'label': 'Night', 'time': '9:00 PM'},
  ];

  @override
  void dispose() {
    _audienceController.dispose();
    super.dispose();
  }

  void _toggleTime(String timeId) {
    setState(() {
      if (_selectedTimes.contains(timeId)) {
        _selectedTimes.remove(timeId);
      } else {
        _selectedTimes.add(timeId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: const Text('Audience & Timing'),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text(
                  'Who is your target audience?',
                  style: AppTextStyles.h2,
                ),
                const SizedBox(height: 8),
                Text(
                  'Describe your ideal customer',
                  style: AppTextStyles.body.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _audienceController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    hintText:
                        'e.g., Young professionals, 25-35, urban, health-conscious',
                  ),
                ),
                const SizedBox(height: 32),
                Text(
                  'Best posting times',
                  style: AppTextStyles.h2,
                ),
                const SizedBox(height: 8),
                Text(
                  'When does your audience engage most? (Select at least 1)',
                  style: AppTextStyles.body.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                ..._timingOptions.map((option) {
                  final isSelected = _selectedTimes.contains(option['id']);
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: CheckboxListTile(
                      value: isSelected,
                      onChanged: (value) => _toggleTime(option['id']!),
                      title: Text(
                        option['label']!,
                        style: AppTextStyles.bodyMedium,
                      ),
                      subtitle: Text(
                        option['time']!,
                        style: AppTextStyles.small,
                      ),
                      activeColor: AppColors.primary,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(24),
            child: ElevatedButton(
              onPressed: _audienceController.text.trim().isNotEmpty &&
                      _selectedTimes.isNotEmpty
                  ? () {
                      context.push(
                        '/content-planning/packages',
                        extra: {
                          'goals': widget.goals,
                          'themes': widget.themes,
                          'audience': _audienceController.text.trim(),
                          'times': _selectedTimes,
                        },
                      );
                    }
                  : null,
              child: const Text('Continue'),
            ),
          ),
        ],
      ),
    );
  }
}
