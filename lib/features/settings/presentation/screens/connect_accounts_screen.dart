import 'package:flutter/material.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../shared/widgets/app_snackbar.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../social/data/models/social_page_model.dart';
import '../../../social/data/providers/social_connections_provider.dart';

class ConnectAccountsScreen extends ConsumerStatefulWidget {
  const ConnectAccountsScreen({super.key});

  @override
  ConsumerState<ConnectAccountsScreen> createState() =>
      _ConnectAccountsScreenState();
}

class _ConnectAccountsScreenState extends ConsumerState<ConnectAccountsScreen> {
  bool _isConnecting = false;
  bool _isDisposed = false; // Track disposal state

  // Platform definitions
  final List<SocialPlatform> _platforms = [
    SocialPlatform(
      name: 'Facebook',
      platform: 'facebook',
      icon: Icons.facebook,
      color: const Color(0xFF1877F2),
      permissions: [
        'pages_show_list',
        'pages_messaging',
        'pages_manage_posts',
        'pages_read_engagement',
        'pages_manage_engagement',
        'instagram_basic',
        'instagram_manage_messages',
        'instagram_content_publish',
        'instagram_manage_comments',
      ],
    ),
    SocialPlatform(
      name: 'Instagram',
      platform: 'instagram',
      icon: Icons.camera_alt,
      color: const Color(0xFFE4405F),
      permissions: [], // Instagram uses Facebook login
    ),
    SocialPlatform(
      name: 'TikTok',
      platform: 'tiktok',
      icon: Icons.music_note,
      color: Colors.black,
      permissions: ['user.info.basic', 'video.upload', 'video.publish'],
    ),
  ];

  @override
  void initState() {
    super.initState();
    // Load connections when screen initializes
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_isDisposed) {
        ref.read(socialConnectionsProvider.notifier).loadConnections();
      }
    });
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }

  /// Connect with Facebook SDK and navigate to page selection
  /// Uses REGULAR login mode (not Limited Login) for server-side API access
  Future<void> _connectWithFacebook() async {
    if (_isConnecting || _isDisposed) return;
    setState(() => _isConnecting = true);

    try {
      // First, check if already logged in and log out to ensure fresh token
      final currentToken = await FacebookAuth.instance.accessToken;
      if (currentToken != null) {
        await FacebookAuth.instance.logOut();
      }
      
      // Login with Facebook SDK using REGULAR login behavior
      // This ensures we get a proper access token for Graph API server-side calls
      final result = await FacebookAuth.instance.login(
        permissions:
            _platforms.firstWhere((p) => p.platform == 'facebook').permissions,
        loginBehavior: LoginBehavior.nativeWithFallback, // Use regular login, not Limited Login
      );

      if (_isDisposed) return;

      if (result.status == LoginStatus.success) {
        final accessToken = result.accessToken?.token;
        final userData = await FacebookAuth.instance.getUserData();
        final userName = userData['name'] as String?;

        print('✅ [FACEBOOK] Login successful');
        print('   Token type: ${result.accessToken?.runtimeType}');
        print('   Has token: ${accessToken != null}');
        print('   Token length: ${accessToken?.length ?? 0}');

        if (accessToken != null && mounted && !_isDisposed) {
          // Navigate to page selection screen
          final success = await context.push<bool>(
            '/social/select-pages',
            extra: {
              'accessToken': accessToken,
              'userName': userName,
            },
          );

          // Show success message if pages were connected
          if (success == true && mounted && !_isDisposed) {
            AppSnackBar.showSuccess(context, 'Pages connected successfully!');
          }
        } else {
          print('❌ [FACEBOOK] No access token received');
          if (mounted && !_isDisposed) {
            AppSnackBar.showError(
              context,
              'Could not get access token. Please try again.',
            );
          }
        }
      } else if (result.status == LoginStatus.cancelled) {
        if (mounted && !_isDisposed) {
          AppSnackBar.showInfo(context, 'Login cancelled');
        }
      } else {
        print('❌ [FACEBOOK] Login failed: ${result.message}');
        throw Exception(result.message ?? 'Facebook login failed');
      }
    } catch (e) {
      print('ERROR - Facebook Connect Failed: $e');
      if (mounted && !_isDisposed) {
        AppSnackBar.showError(context, 'Failed to connect. Please try again.');
      }
    } finally {
      if (mounted && !_isDisposed) {
        setState(() => _isConnecting = false);
      }
    }
  }

  /// Connect with TikTok via OAuth (for future use)
  // ignore: unused_element
  Future<void> _connectWithTikTok() async {
    if (_isConnecting || _isDisposed) return;
    setState(() => _isConnecting = true);

    try {
      final uri = Uri.parse('https://www.tiktok.com/auth/authorize/');
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);

        if (mounted && !_isDisposed) {
          final shouldRefresh = await AppDialog.showConfirm(
            context: context,
            title: 'Complete Authentication',
            message:
                'After you finish connecting in the browser, tap "Done" to refresh.',
            confirmText: 'Done',
            cancelText: 'Cancel',
          );

          if (shouldRefresh && !_isDisposed) {
            ref.read(socialConnectionsProvider.notifier).loadConnections();
          }
        }
      } else {
        throw Exception('Could not launch browser');
      }
    } catch (e) {
      print('ERROR - TikTok Connect Failed: $e');
      if (mounted && !_isDisposed) {
        AppSnackBar.showError(context, 'TikTok connection not available yet.');
      }
    } finally {
      if (mounted && !_isDisposed) {
        setState(() => _isConnecting = false);
      }
    }
  }

  /// Navigate to manage pages screen
  void _manageFacebookPages() async {
    if (_isDisposed) return;
    await context.push('/social/manage-pages', extra: {'platform': 'facebook'});
    // Refresh after returning from manage pages
    if (!_isDisposed) {
      ref.read(socialConnectionsProvider.notifier).loadConnections();
    }
  }

  /// Navigate to manage pages (all platforms)
  void _manageAllPages() async {
    if (_isDisposed) return;
    await context.push('/social/manage-pages', extra: {'platform': 'all'});
    // Refresh after returning from manage pages
    if (!_isDisposed) {
      ref.read(socialConnectionsProvider.notifier).loadConnections();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Watch the state from Riverpod
    final state = ref.watch(socialConnectionsProvider);
    final connections = state.connections;
    final isLoading = state.isLoading;
    final totalConnected = connections.where((c) => c.isConnected).length;
    final totalExpired = connections.where((c) => c.isExpired).length;

    // Handle error with proper disposal check
    final error = state.error;
    if (error != null && !_isDisposed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_isDisposed) {
          AppSnackBar.showError(context, error);
          ref.read(socialConnectionsProvider.notifier).clearError();
        }
      });
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: const Text('Connect Accounts'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        actions: [
          if (totalConnected > 0)
            TextButton.icon(
              onPressed: _manageAllPages,
              icon: const Icon(Icons.settings, size: 18),
              label: const Text('Manage'),
            ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () async {
                if (!_isDisposed) {
                  await ref
                      .read(socialConnectionsProvider.notifier)
                      .loadConnections();
                }
              },
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Header
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.link, color: AppColors.primary),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Connect your social accounts to publish posts automatically and enable AI chatbot.',
                            style: AppTextStyles.body.copyWith(
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Expired Warning
                  if (totalExpired > 0) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.warning.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.warning.withOpacity(0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.warning_amber_rounded,
                              color: AppColors.warning),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              '$totalExpired connection${totalExpired > 1 ? 's' : ''} need${totalExpired == 1 ? 's' : ''} to be reconnected',
                              style: AppTextStyles.body.copyWith(
                                color: AppColors.warning,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: _manageAllPages,
                            child: const Text('Fix'),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 24),

                  // Facebook/Instagram Card (combined)
                  _buildFacebookInstagramCard(state),

                  const SizedBox(height: 12),

                  // TikTok Card
                  _buildTikTokCard(state),

                  const SizedBox(height: 24),

                  // Info text
                  Text(
                    'Your credentials are securely stored and never shared.',
                    style: AppTextStyles.small.copyWith(
                      color: AppColors.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildFacebookInstagramCard(SocialConnectionsState state) {
    final fbConnections = state.facebookConnections;
    final igConnections = state.instagramConnections;
    final fbCount = state.facebookCount;
    final igCount = state.instagramCount;
    final hasAnyConnections = fbCount > 0 || igCount > 0;
    final hasExpired = fbConnections.any((c) => c.isExpired) ||
        igConnections.any((c) => c.isExpired);

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: hasExpired
            ? BorderSide(color: AppColors.warning, width: 2)
            : BorderSide.none,
      ),
      child: Column(
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                // Facebook Icon
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1877F2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child:
                      const Icon(Icons.facebook, color: Colors.white, size: 28),
                ),
                const SizedBox(width: 12),

                // Info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Facebook & Instagram',
                          style: AppTextStyles.bodyMedium),
                      const SizedBox(height: 4),
                      if (hasAnyConnections)
                        Row(
                          children: [
                            if (fbCount > 0) ...[
                              Icon(Icons.facebook,
                                  size: 14, color: const Color(0xFF1877F2)),
                              const SizedBox(width: 4),
                              Text(
                                '$fbCount page${fbCount > 1 ? 's' : ''}',
                                style: AppTextStyles.small.copyWith(
                                  color: AppColors.success,
                                ),
                              ),
                            ],
                            if (fbCount > 0 && igCount > 0)
                              const SizedBox(width: 12),
                            if (igCount > 0) ...[
                              Icon(Icons.camera_alt,
                                  size: 14, color: const Color(0xFFE4405F)),
                              const SizedBox(width: 4),
                              Text(
                                '$igCount account${igCount > 1 ? 's' : ''}',
                                style: AppTextStyles.small.copyWith(
                                  color: AppColors.success,
                                ),
                              ),
                            ],
                          ],
                        )
                      else
                        Text(
                          'Not connected',
                          style: AppTextStyles.small.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),

                // Status Badge
                if (hasExpired)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.warning.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.warning, size: 14, color: AppColors.warning),
                        const SizedBox(width: 4),
                        Text(
                          'Expired',
                          style: AppTextStyles.small.copyWith(
                            color: AppColors.warning,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  )
                else if (hasAnyConnections)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.success.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.check_circle,
                            size: 14, color: AppColors.success),
                        const SizedBox(width: 4),
                        Text(
                          'Connected',
                          style: AppTextStyles.small.copyWith(
                            color: AppColors.success,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),

          // Connected Pages Preview (if any)
          if (hasAnyConnections) ...[
            Divider(height: 1, color: AppColors.divider),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Column(
                children: [
                  // Show first 2 connected pages
                  ...fbConnections.take(2).map((conn) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _buildMiniPageRow(conn),
                      )),
                  ...igConnections.take(2 - fbConnections.take(2).length).map(
                        (conn) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _buildMiniPageRow(conn),
                        ),
                      ),
                  if (fbCount + igCount > 2)
                    Text(
                      '+ ${fbCount + igCount - 2} more',
                      style: AppTextStyles.small.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
          ],

          // Actions
          Divider(height: 1, color: AppColors.divider),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                if (hasAnyConnections) ...[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _manageFacebookPages,
                      icon: const Icon(Icons.settings, size: 18),
                      label: const Text('Manage'),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isConnecting ? null : _connectWithFacebook,
                    icon: _isConnecting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Icon(
                            hasAnyConnections ? Icons.add : Icons.link,
                            size: 18,
                          ),
                    label: Text(hasAnyConnections ? 'Add More' : 'Connect'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTikTokCard(SocialConnectionsState state) {
    final tiktokConnections = state.tiktokConnections;
    final isConnected = tiktokConnections.any((c) => c.isConnected);
    final hasExpired = tiktokConnections.any((c) => c.isExpired);

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            // TikTok Icon
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(12),
              ),
              child:
                  const Icon(Icons.music_note, color: Colors.white, size: 28),
            ),
            const SizedBox(width: 16),

            // Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('TikTok', style: AppTextStyles.bodyMedium),
                  const SizedBox(height: 4),
                  Text(
                    isConnected
                        ? (hasExpired ? 'Session expired' : 'Connected')
                        : 'Coming soon',
                    style: AppTextStyles.small.copyWith(
                      color: isConnected
                          ? (hasExpired ? AppColors.warning : AppColors.success)
                          : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),

            // Action Button
            if (_isConnecting)
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else if (isConnected)
              OutlinedButton(
                onPressed: () {
                  // TODO: Manage TikTok
                },
                child: const Text('Manage'),
              )
            else
              ElevatedButton(
                onPressed: null, // Disabled for now
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.grey,
                ),
                child: const Text('Soon'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMiniPageRow(PageConnection connection) {
    return Row(
      children: [
        // Platform indicator
        Icon(
          connection.isFacebook ? Icons.facebook : Icons.camera_alt,
          size: 16,
          color: connection.isFacebook
              ? const Color(0xFF1877F2)
              : const Color(0xFFE4405F),
        ),
        const SizedBox(width: 8),

        // Name
        Expanded(
          child: Text(
            connection.pageName,
            style: AppTextStyles.small,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),

        // Status indicator
        if (connection.isExpired)
          Icon(Icons.warning, size: 14, color: AppColors.warning)
        else if (connection.aiEnabled)
          Icon(Icons.smart_toy, size: 14, color: AppColors.primary),
      ],
    );
  }
}

// Data Models
class SocialPlatform {
  final String name;
  final String platform;
  final IconData icon;
  final Color color;
  final List<String> permissions;

  SocialPlatform({
    required this.name,
    required this.platform,
    required this.icon,
    required this.color,
    required this.permissions,
  });
}
