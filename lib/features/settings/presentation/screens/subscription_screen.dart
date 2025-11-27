import 'package:flutter/material.dart';
// TODO: Re-enable when webview_flutter is added back (requires Xcode 15+)
// import 'package:webview_flutter/webview_flutter.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/network/dio_client.dart';
import 'package:intl/intl.dart';

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key});

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  bool _isLoading = false;
  String _status = 'trial';
  DateTime? _expiryDate;

  @override
  void initState() {
    super.initState();
    _loadSubscription();
  }

  Future<void> _loadSubscription() async {
    setState(() => _isLoading = true);

    try {
      final dio = DioClient().dio;
      final response = await dio.get('/brands/current/subscription');

      setState(() {
        _status = response.data['status'] ?? 'trial';
        final expiry = response.data['expiry'];
        _expiryDate = expiry != null ? DateTime.parse(expiry) : null;
      });
    } catch (e) {
      print('ERROR - Loading subscription: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading subscription: $e')),
        );
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _subscribe() async {
    try {
      setState(() => _isLoading = true);

      final dio = DioClient().dio;
      final response = await dio.post('/payment/create-invoice');

      final paymentUrl = response.data['payment_url'];
      final invoiceId = response.data['invoice_id'];

      if (!mounted) return;

      // TODO: Re-enable when webview_flutter is added back
      // Navigate to payment WebView
      /* final success = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder:
              (context) =>
                  PaymentWebView(url: paymentUrl, invoiceId: invoiceId),
        ),
      ); */

      // Temporary: Show message that WebView is not available
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text(
                  'Payment WebView temporarily disabled. Update Xcode to 15+ to enable.')),
        );
      }

      const success = false; // Temporary
      if (success == true) {
        await _loadSubscription();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Subscription activated!')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Payment failed: $e')));
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isActive = _status == 'active';
    final isTrial = _status == 'trial';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: const Text('Subscription'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Current Status Card
                  Card(
                    color: isActive
                        ? AppColors.success.withValues(alpha: 0.1)
                        : null,
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          Icon(
                            isActive
                                ? Icons.check_circle
                                : Icons.hourglass_empty,
                            size: 48,
                            color: isActive
                                ? AppColors.success
                                : AppColors.warning,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            isActive
                                ? 'Premium Active'
                                : isTrial
                                    ? 'Trial Period'
                                    : 'Inactive',
                            style: AppTextStyles.h2,
                          ),
                          if (_expiryDate != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              'Expires: ${DateFormat('MMM d, yyyy').format(_expiryDate!)}',
                              style: AppTextStyles.body.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),

                  // Pricing Card
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Premium Plan', style: AppTextStyles.h2),
                          const SizedBox(height: 8),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '฿299',
                                style: AppTextStyles.h1.copyWith(
                                  color: AppColors.primary,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  '/ month',
                                  style: AppTextStyles.body.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),

                          // Benefits
                          _buildBenefit('Unlimited AI-generated posts'),
                          _buildBenefit('Auto-posting to all platforms'),
                          _buildBenefit('Advanced content customization'),
                          _buildBenefit('Priority support'),
                          _buildBenefit('Analytics & insights'),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),

                  // Subscribe Button
                  if (!isActive)
                    ElevatedButton(
                      onPressed: _isLoading ? null : _subscribe,
                      child: _isLoading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation(
                                  Colors.white,
                                ),
                              ),
                            )
                          : Text(
                              isTrial
                                  ? 'Upgrade to Premium'
                                  : 'Renew Subscription',
                            ),
                    ),

                  if (isTrial) ...[
                    const SizedBox(height: 16),
                    Text(
                      'Your trial includes all premium features for 7 days.',
                      style: AppTextStyles.small.copyWith(
                        color: AppColors.textSecondary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _buildBenefit(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Icon(Icons.check_circle, size: 20, color: AppColors.success),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: AppTextStyles.body)),
        ],
      ),
    );
  }
}

// TODO: Re-enable when webview_flutter is added back (requires Xcode 15+)
/*
class PaymentWebView extends StatefulWidget {
  final String url;
  final String invoiceId;

  const PaymentWebView({super.key, required this.url, required this.invoiceId});

  @override
  State<PaymentWebView> createState() => _PaymentWebViewState();
}

class _PaymentWebViewState extends State<PaymentWebView> {
  late final WebViewController _controller;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _controller =
        WebViewController()
          ..setJavaScriptMode(JavaScriptMode.unrestricted)
          ..setNavigationDelegate(
            NavigationDelegate(
              onPageStarted: (String url) {
                // Check if success URL
                if (url.contains('/payment/success') ||
                    url.contains('success=true')) {
                  _verifyPayment();
                }
              },
              onPageFinished: (String url) {
                setState(() => _isLoading = false);
              },
            ),
          )
          ..loadRequest(Uri.parse(widget.url));
  }

  Future<void> _verifyPayment() async {
    try {
      final dio = DioClient().dio;
      await dio.get('/payment/${widget.invoiceId}/status');

      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Payment verification failed')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Complete Payment')),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_isLoading) const Center(child: CircularProgressIndicator()),
        ],
      ),
    );
  }
}
*/
