import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:table_calendar/table_calendar.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../shared/models/post_model.dart';
import '../../../../shared/widgets/app_snackbar.dart';
import 'package:intl/intl.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  CalendarFormat _calendarFormat = CalendarFormat.month;
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;
  bool _isLoading = false;
  List<Post> _posts = [];

  @override
  void initState() {
    super.initState();
    _selectedDay = _focusedDay;
    _loadPosts();
  }

  Future<void> _loadPosts() async {
    setState(() => _isLoading = true);

    try {
      final dio = DioClient().dio;
      final response = await dio.get('/posts');

      setState(() {
        _posts = (response.data['data'] as List? ?? [])
            .map((json) => Post.fromJson(json))
            .toList();
      });
    } catch (e) {
      // Log technical details
      print('ERROR - Loading Posts Failed: $e');

      if (mounted) {
        AppSnackBar.showError(
          context,
          'Unable to load posts. Please try again.',
        );
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  List<Post> _getPostsForDay(DateTime day) {
    return _posts.where((post) {
      return isSameDay(post.scheduledTime, day);
    }).toList();
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'draft':
        return AppColors.warning;
      case 'approved':
        return AppColors.success;
      case 'posted':
        return AppColors.primary;
      default:
        return AppColors.textSecondary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final todayPosts = _getPostsForDay(_selectedDay ?? DateTime.now());

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: const Text('Content Calendar'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadPosts),
        ],
      ),
      body: Column(
        children: [
          // Calendar
          Card(
            margin: const EdgeInsets.all(16),
            child: TableCalendar(
              firstDay: DateTime.utc(2024, 1, 1),
              lastDay: DateTime.utc(2025, 12, 31),
              focusedDay: _focusedDay,
              selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
              calendarFormat: _calendarFormat,
              onDaySelected: (selectedDay, focusedDay) {
                setState(() {
                  _selectedDay = selectedDay;
                  _focusedDay = focusedDay;
                });
              },
              onFormatChanged: (format) {
                setState(() => _calendarFormat = format);
              },
              onPageChanged: (focusedDay) {
                _focusedDay = focusedDay;
              },
              calendarStyle: CalendarStyle(
                selectedDecoration: const BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
                todayDecoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.3),
                  shape: BoxShape.circle,
                ),
                markerDecoration: const BoxDecoration(
                  color: AppColors.secondary,
                  shape: BoxShape.circle,
                ),
              ),
              eventLoader: _getPostsForDay,
            ),
          ),

          // Posts List
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  DateFormat(
                    'EEEE, MMM d',
                  ).format(_selectedDay ?? DateTime.now()),
                  style: AppTextStyles.h3,
                ),
                Text(
                  '${todayPosts.length} posts',
                  style: AppTextStyles.caption,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Posts list or loading
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : todayPosts.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.event_available,
                              size: 64,
                              color: AppColors.textSecondary,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'No posts scheduled',
                              style: AppTextStyles.body.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _loadPosts,
                        child: ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: todayPosts.length,
                          itemBuilder: (context, index) {
                            final post = todayPosts[index];
                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              child: InkWell(
                                onTap: () => context.push('/post/${post.id}'),
                                borderRadius: BorderRadius.circular(12),
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Row(
                                    children: [
                                      // Image
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: post.imageUrl != null
                                            ? Image.network(
                                                post.imageUrl!,
                                                width: 80,
                                                height: 80,
                                                fit: BoxFit.cover,
                                                errorBuilder: (_, __, ___) =>
                                                    Container(
                                                  width: 80,
                                                  height: 80,
                                                  color: AppColors.surface,
                                                  child: Icon(
                                                    Icons.image,
                                                    color:
                                                        AppColors.textSecondary,
                                                  ),
                                                ),
                                              )
                                            : Container(
                                                width: 80,
                                                height: 80,
                                                color: AppColors.surface,
                                                child: Icon(
                                                  Icons.image,
                                                  color:
                                                      AppColors.textSecondary,
                                                ),
                                              ),
                                      ),
                                      const SizedBox(width: 12),

                                      // Content
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              post.caption,
                                              style: AppTextStyles.body,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            const SizedBox(height: 4),
                                            Row(
                                              children: [
                                                Icon(
                                                  _getPlatformIcon(
                                                    post.platformTarget,
                                                  ),
                                                  size: 16,
                                                  color:
                                                      AppColors.textSecondary,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  DateFormat(
                                                    'HH:mm',
                                                  ).format(post.scheduledTime),
                                                  style: AppTextStyles.small,
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),

                                      // Status badge
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: _getStatusColor(
                                            post.status,
                                          ).withValues(alpha: 0.1),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: Text(
                                          post.status.toUpperCase(),
                                          style: AppTextStyles.small.copyWith(
                                            color: _getStatusColor(post.status),
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  IconData _getPlatformIcon(String platform) {
    switch (platform.toLowerCase()) {
      case 'facebook':
        return Icons.facebook;
      case 'instagram':
        return Icons.camera_alt;
      case 'tiktok':
        return Icons.music_note;
      default:
        return Icons.share;
    }
  }
}
