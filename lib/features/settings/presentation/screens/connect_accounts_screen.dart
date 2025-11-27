import 'package:flutter/material.dart';
// TODO: Re-enable when webview_flutter is added back (requires Xcode 15+)
// import 'package:webview_flutter/webview_flutter.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../shared/widgets/app_snackbar.dart';

class ConnectAccountsScreen extends StatefulWidget {
  const ConnectAccountsScreen({super.key});

  @override
  State<ConnectAccountsScreen> createState() => _ConnectAccountsScreenState();
}

class _ConnectAccountsScreenState extends State<ConnectAccountsScreen> {
  bool _isLoading = false;
  List<Map<String, dynamic>> _connections = [];

  final List<Map<String, dynamic>> _platforms = [
    {
      'name': 'Facebook',
      'icon': Icons.facebook,
      'platform': 'facebook',
      'color': const Color(0xFF1877F2),
    },
    {
      'name': 'Instagram',
      'icon': Icons.camera_alt,
      'platform': 'instagram',
      'color': const Color(0xFFE4405F),
    },
    {
      'name': 'TikTok',
      'icon': Icons.music_note,
      'platform': 'tiktok',
      'color': Colors.black,
    },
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
            .map((e) => e as Map<String, dynamic>)
            .toList();
      });
    } catch (e) {
      // Log technical details
      print('ERROR - Loading Connections Failed: $e');

      if (mounted) {
        AppSnackBar.showError(
          context,
          'Unable to load connections. Please try again.',
        );
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  bool _isConnected(String platform) {
    return _connections.any((c) => c['platform'] == platform);
  }

  Future<void> _connect(String platform) async {
    try {
      final dio = DioClient().dio;
      // Fetch OAuth URL (temporarily unused until WebView is enabled)
      await dio.get('/brands/current/social/$platform/connect');
      // final authUrl = response.data['url']; // Will be used when WebView is enabled

      if (!mounted) return;

      // TODO: Re-enable when webview_flutter is added back
      // Navigate to WebView
      /* final authUrl = response.data['url'];
         final success = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (context) => OAuthWebView(url: authUrl, platform: platform),
        ),
      ); */

      // Temporary: Show message that WebView is not available
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text(
                  'WebView temporarily disabled. Update Xcode to 15+ to enable.')),
        );
      }

      const success = false; // Temporary
      if (success == true) {
        await _loadConnections();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('${platform.capitalize()} connected!')),
          );
        }
      }
    } catch (e) {
      // Log technical details
      print('ERROR - Connect Account Failed: $e');

      if (mounted) {
        AppSnackBar.showError(
          context,
          'Unable to connect account. Please try again.',
        );
      }
    }
  }

  Future<void> _disconnect(String platform) async {
    // Find the connection ID for this platform
    final connection = _connections.firstWhere(
      (c) => c['platform'] == platform,
      orElse: () => <String, dynamic>{},
    );

    if (connection.isEmpty || connection['id'] == null) {
      if (mounted) {
        AppSnackBar.showError(
          context,
          'Connection not found',
        );
      }
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Disconnect ${platform.capitalize()}?'),
        content: const Text(
          'Posts will no longer be published to this platform.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
            ),
            child: const Text('Disconnect'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final dio = DioClient().dio;
      final connectionId = connection['id'];
      await dio.delete('/brands/current/social/$connectionId');
      await _loadConnections();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${platform.capitalize()} disconnected')),
        );
      }
    } catch (e) {
      // Log technical details
      print('ERROR - Disconnect Failed: $e');

      if (mounted) {
        AppSnackBar.showError(
          context,
          'Unable to disconnect. Please try again.',
        );
      }
    }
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
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Connect your social media accounts to publish posts automatically.',
                  style: AppTextStyles.body.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 24),
                ..._platforms.map((platform) {
                  final isConnected = _isConnected(platform['platform']);

                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(16),
                      leading: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: platform['color'],
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(platform['icon'], color: Colors.white),
                      ),
                      title: Text(
                        platform['name'],
                        style: AppTextStyles.bodyMedium,
                      ),
                      subtitle: Text(
                        isConnected ? 'Connected' : 'Not connected',
                        style: AppTextStyles.small.copyWith(
                          color: isConnected
                              ? AppColors.success
                              : AppColors.textSecondary,
                        ),
                      ),
                      trailing: isConnected
                          ? OutlinedButton(
                              onPressed: () =>
                                  _disconnect(platform['platform']),
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(color: AppColors.error),
                              ),
                              child: Text(
                                'Disconnect',
                                style: TextStyle(color: AppColors.error),
                              ),
                            )
                          : ElevatedButton(
                              onPressed: () => _connect(platform['platform']),
                              child: const Text('Connect'),
                            ),
                    ),
                  );
                }),
              ],
            ),
    );
  }
}

// TODO: Re-enable when webview_flutter is added back (requires Xcode 15+)
/*
class OAuthWebView extends StatefulWidget {
  final String url;
  final String platform;

  const OAuthWebView({super.key, required this.url, required this.platform});

  @override
  State<OAuthWebView> createState() => _OAuthWebViewState();
}

class _OAuthWebViewState extends State<OAuthWebView> {
  late final WebViewController _controller;

  @override
  void initState() {
    super.initState();
    _controller =
        WebViewController()
          ..setJavaScriptMode(JavaScriptMode.unrestricted)
          ..setNavigationDelegate(
            NavigationDelegate(
              onPageStarted: (String url) {
                // Check if callback URL
                if (url.contains('/social/${widget.platform}/callback')) {
                  // Success!
                  Navigator.pop(context, true);
                }
              },
            ),
          )
          ..loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Connect ${widget.platform.capitalize()}')),
      body: WebViewWidget(controller: _controller),
    );
  }
}
*/

extension StringExtension on String {
  String capitalize() {
    return "${this[0].toUpperCase()}${substring(1)}";
  }
}
