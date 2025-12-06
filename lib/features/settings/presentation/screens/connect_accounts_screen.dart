import 'package:flutter/material.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../shared/widgets/app_snackbar.dart';
import '../../../../shared/widgets/app_dialog.dart';
import 'package:dio/dio.dart';

class ConnectAccountsScreen extends StatefulWidget {
  const ConnectAccountsScreen({super.key});

  @override
  State<ConnectAccountsScreen> createState() => _ConnectAccountsScreenState();
}

class _ConnectAccountsScreenState extends State<ConnectAccountsScreen> {
  bool _isLoading = false;
  bool _isConnecting = false;
  List<SocialConnection> _connections = [];

  final List<SocialPlatform> _platforms = [
    SocialPlatform(
      name: 'Facebook',
      platform: 'facebook',
      icon: Icons.facebook,
      color: const Color(0xFF1877F2),
      permissions: [
        'pages_manage_posts',
        'pages_read_engagement',
        'pages_show_list'
      ],
    ),
    SocialPlatform(
      name: 'Instagram',
      platform: 'instagram',
      icon: Icons.camera_alt,
      color: const Color(0xFFE4405F),
      permissions: ['instagram_basic', 'instagram_content_publish'],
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
    _loadConnections();
  }

  Future<void> _loadConnections() async {
    setState(() => _isLoading = true);

    try {
      final dio = DioClient().dio;
      final response = await dio.get('/brands/current/social');

      setState(() {
        _connections = (response.data['data'] as List? ?? [])
            .map((e) => SocialConnection.fromJson(e))
            .toList();
      });
    } on DioException catch (e) {
      print('ERROR - Loading Connections: $e');
      // Silently fail - will show all platforms as "Not connected"
    } finally {
      setState(() => _isLoading = false);
    }
  }

  SocialConnection? _getConnection(String platform) {
    try {
      return _connections.firstWhere((c) => c.platform == platform);
    } catch (_) {
      return null;
    }
  }

  Future<void> _connectWithSDK(SocialPlatform platform) async {
    if (_isConnecting) return;

    setState(() => _isConnecting = true);

    try {
      String? accessToken;
      String? accountName;

      // Use native SDK based on platform
      if (platform.platform == 'facebook' || platform.platform == 'instagram') {
        // Facebook/Instagram use the same SDK
        final result = await FacebookAuth.instance.login(
          permissions: platform.permissions,
        );

        if (result.status == LoginStatus.success) {
          // Note: Use .token for v6.x, .tokenString for v7.x
          accessToken = result.accessToken?.token;

          // Get user profile for account name
          final userData = await FacebookAuth.instance.getUserData();
          accountName = userData['name'] as String?;

          print('Facebook login success: $accountName');
        } else if (result.status == LoginStatus.cancelled) {
          if (mounted) {
            AppSnackBar.showInfo(context, 'Login cancelled');
          }
          return;
        } else {
          throw Exception(result.message ?? 'Facebook login failed');
        }
      } else if (platform.platform == 'tiktok') {
        // TikTok doesn't have a Flutter SDK, use OAuth fallback
        await _connectWithOAuth(platform);
        return;
      }

      if (accessToken == null) {
        throw Exception('Failed to get access token');
      }

      // Send token to backend
      final dio = DioClient().dio;
      final data = <String, dynamic>{
        'access_token': accessToken,
      };
      if (accountName != null) {
        data['account_name'] = accountName;
      }

      final response = await dio.post(
        '/brands/current/social/${platform.platform}/connect-sdk',
        data: data,
      );

      if (mounted) {
        final connectedName = response.data['account_name'] ?? platform.name;
        AppSnackBar.showSuccess(
            context, '$connectedName connected successfully!');
        await _loadConnections();
      }
    } on DioException catch (e) {
      print('ERROR - SDK Connect Failed: $e');

      // Check for specific errors
      final errorMessage = e.response?.data['error'] as String?;

      if (errorMessage?.contains('multiple pages') == true) {
        // User has multiple pages, need to select one
        if (mounted) {
          _showPageSelector(platform);
        }
      } else if (e.response?.statusCode == 503) {
        // OAuth not configured on backend, try browser fallback
        if (mounted) {
          AppSnackBar.showInfo(context, 'Using browser login...');
          await _connectWithOAuth(platform);
        }
      } else {
        if (mounted) {
          AppSnackBar.showError(
              context, 'Failed to connect. Please try again.');
        }
      }
    } catch (e) {
      print('ERROR - Connect Failed: $e');
      if (mounted) {
        AppSnackBar.showError(context, 'Connection failed. Please try again.');
      }
    } finally {
      if (mounted) {
        setState(() => _isConnecting = false);
      }
    }
  }

  Future<void> _connectWithOAuth(SocialPlatform platform) async {
    try {
      final dio = DioClient().dio;
      final response =
          await dio.get('/brands/current/social/${platform.platform}/connect');

      final oauthUrl = response.data['url'] as String?;
      if (oauthUrl == null) {
        throw Exception('No OAuth URL returned');
      }

      // Open in external browser
      final uri = Uri.parse(oauthUrl);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);

        if (mounted) {
          // Show dialog to refresh after user completes OAuth
          final shouldRefresh = await AppDialog.showConfirm(
            context: context,
            title: 'Complete Authentication',
            message:
                'After you finish connecting in the browser, tap "Done" to refresh.',
            confirmText: 'Done',
            cancelText: 'Cancel',
          );

          if (shouldRefresh) {
            await _loadConnections();
          }
        }
      } else {
        throw Exception('Could not launch browser');
      }
    } catch (e) {
      print('ERROR - OAuth Connect Failed: $e');
      if (mounted) {
        AppSnackBar.showError(context, 'Could not open login page.');
      }
    }
  }

  Future<void> _showPageSelector(SocialPlatform platform) async {
    // TODO: Implement page selector for users with multiple Facebook Pages
    // This would fetch pages from Facebook and let user choose
    AppSnackBar.showInfo(
      context,
      'You have multiple pages. Please select a page in the Facebook app.',
    );
  }

  Future<void> _disconnect(SocialPlatform platform) async {
    final connection = _getConnection(platform.platform);
    if (connection == null) return;

    final confirmed = await AppDialog.showConfirm(
      context: context,
      title: 'Disconnect ${platform.name}?',
      message: 'Posts will no longer be published to this account. '
          'You can reconnect anytime.',
      confirmText: 'Disconnect',
      cancelText: 'Cancel',
      isDestructive: true,
    );

    if (!confirmed) return;

    try {
      final dio = DioClient().dio;
      await dio.delete('/brands/current/social/${connection.id}');

      // Also logout from Facebook SDK if it's Facebook
      if (platform.platform == 'facebook' || platform.platform == 'instagram') {
        await FacebookAuth.instance.logOut();
      }

      await _loadConnections();

      if (mounted) {
        AppSnackBar.showSuccess(context, '${platform.name} disconnected');
      }
    } on DioException catch (e) {
      print('ERROR - Disconnect Failed: $e');
      if (mounted) {
        AppSnackBar.showError(
            context, 'Failed to disconnect. Please try again.');
      }
    }
  }

  Future<void> _reconnect(SocialPlatform platform) async {
    // For expired connections, just connect again
    await _connectWithSDK(platform);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: const Text('Connect Accounts'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadConnections,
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
                  const SizedBox(height: 24),

                  // Platform Cards
                  ..._platforms.map((platform) => _buildPlatformCard(platform)),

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

  Widget _buildPlatformCard(SocialPlatform platform) {
    final connection = _getConnection(platform.platform);
    final isConnected = connection != null;
    final isExpired = connection?.status == 'expired';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            // Platform Icon
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: platform.color,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(platform.icon, color: Colors.white, size: 28),
            ),
            const SizedBox(width: 16),

            // Platform Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(platform.name, style: AppTextStyles.bodyMedium),
                  const SizedBox(height: 4),
                  if (connection != null && !isExpired) ...[
                    Row(
                      children: [
                        Icon(Icons.check_circle,
                            size: 14, color: AppColors.success),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            connection.accountName ?? 'Connected',
                            style: AppTextStyles.small.copyWith(
                              color: AppColors.success,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ] else if (isExpired) ...[
                    Row(
                      children: [
                        Icon(Icons.warning, size: 14, color: AppColors.warning),
                        const SizedBox(width: 4),
                        Text(
                          'Session expired',
                          style: AppTextStyles.small.copyWith(
                            color: AppColors.warning,
                          ),
                        ),
                      ],
                    ),
                  ] else ...[
                    Text(
                      'Not connected',
                      style: AppTextStyles.small.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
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
            else if (isExpired)
              ElevatedButton(
                onPressed: () => _reconnect(platform),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.warning,
                ),
                child: const Text('Reconnect'),
              )
            else if (isConnected)
              OutlinedButton(
                onPressed: () => _disconnect(platform),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: AppColors.error),
                ),
                child: Text(
                  'Disconnect',
                  style: TextStyle(color: AppColors.error),
                ),
              )
            else
              ElevatedButton(
                onPressed: () => _connectWithSDK(platform),
                child: const Text('Connect'),
              ),
          ],
        ),
      ),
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

class SocialConnection {
  final String id;
  final String brandId;
  final String platform;
  final String? providerAccountId;
  final String? accountName;
  final String status;
  final DateTime? tokenExpiresAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  SocialConnection({
    required this.id,
    required this.brandId,
    required this.platform,
    this.providerAccountId,
    this.accountName,
    required this.status,
    this.tokenExpiresAt,
    required this.createdAt,
    required this.updatedAt,
  });

  factory SocialConnection.fromJson(Map<String, dynamic> json) {
    return SocialConnection(
      id: json['id'] as String,
      brandId: json['brand_id'] as String? ?? '',
      platform: json['platform'] as String,
      providerAccountId: json['provider_account_id'] as String?,
      accountName: json['account_name'] as String?,
      status: json['status'] as String? ?? 'connected',
      tokenExpiresAt: json['token_expires_at'] != null
          ? DateTime.parse(json['token_expires_at'] as String)
          : null,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : DateTime.now(),
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'] as String)
          : DateTime.now(),
    );
  }
}
