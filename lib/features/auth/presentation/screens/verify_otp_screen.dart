import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:pin_code_fields/pin_code_fields.dart';
import 'package:dio/dio.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/storage/secure_storage.dart';
import '../../../../shared/widgets/app_snackbar.dart';

class VerifyOtpScreen extends StatefulWidget {
  final String phoneNumber;

  const VerifyOtpScreen({super.key, required this.phoneNumber});

  @override
  State<VerifyOtpScreen> createState() => _VerifyOtpScreenState();
}

class _VerifyOtpScreenState extends State<VerifyOtpScreen> {
  final _otpController = TextEditingController();
  bool _isLoading = false;
  bool _isNavigating = false; // Prevent double navigation

  @override
  void dispose() {
    // Only dispose if not already disposed
    if (!_isNavigating) {
      _otpController.dispose();
    }
    super.dispose();
  }

  Future<void> _verifyOTP(String code) async {
    // Prevent multiple calls
    if (code.length != 6 || _isLoading || _isNavigating) return;

    setState(() => _isLoading = true);

    try {
      final dio = DioClient().dio;
      final response = await dio.post(
        '/auth/verify-otp',
        data: {'phone_number': widget.phoneNumber, 'code': code},
      );

      // Save tokens
      final storage = SecureStorage();
      await storage.saveAccessToken(response.data['access_token']);
      await storage.saveRefreshToken(response.data['refresh_token']);
      await storage.saveUserId(response.data['user_id']);
      await storage.savePhoneNumber(widget.phoneNumber);

      // Check mounted before any further operations
      if (!mounted) return;

      // Check if user has brands
      final brandsResponse = await dio.get('/brands');

      // Check mounted again after async call
      if (!mounted) return;

      // Handle both array and object response formats
      List brands;
      if (brandsResponse.data is List) {
        brands = brandsResponse.data as List;
      } else if (brandsResponse.data['brands'] != null) {
        brands = brandsResponse.data['brands'] as List;
      } else if (brandsResponse.data['data'] != null) {
        brands = brandsResponse.data['data'] as List;
      } else {
        brands = [];
      }

      // Mark as navigating to prevent controller disposal issues
      _isNavigating = true;

      // Clear the controller before navigating to prevent callbacks
      _otpController.clear();

      if (brands.isEmpty) {
        // First time user - go to onboarding
        context.go('/onboarding/brand-info');
      } else {
        // Existing user - save brand and go to home
        await storage.saveCurrentBrandId(brands[0]['id']);
        if (mounted) {
          context.go('/home');
        }
      }
    } on DioException catch (e) {
      print('ERROR - OTP Verification Failed: ${e.type}');
      print('Status: ${e.response?.statusCode}');
      print('Response: ${e.response?.data}');

      if (mounted && !_isNavigating) {
        String message = 'Invalid code. Please try again.';

        if (e.response?.statusCode == 401) {
          final errorMsg = e.response?.data?['error']?.toString() ?? '';
          if (errorMsg.contains('attempts')) {
            message = 'Too many incorrect attempts. Please request a new code.';
          } else if (errorMsg.contains('expired')) {
            message = 'Code has expired. Please request a new code.';
          }
        } else if (e.type == DioExceptionType.connectionError) {
          message = 'No internet connection. Please check your network.';
        }

        AppSnackBar.showError(context, message);
      }
    } catch (e) {
      print('UNEXPECTED ERROR: $e');
      if (mounted && !_isNavigating) {
        AppSnackBar.showError(
          context,
          'Something went wrong. Please try again.',
        );
      }
    } finally {
      if (mounted && !_isNavigating) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 40),

              // Title
              Text(
                'Verify Code',
                style: AppTextStyles.h1,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),

              Text(
                'Enter the 6-digit code sent to',
                style: AppTextStyles.body.copyWith(
                  color: AppColors.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),

              Text(
                widget.phoneNumber,
                style: AppTextStyles.bodyMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 40),

              // PIN Input
              PinCodeTextField(
                appContext: context,
                length: 6,
                controller: _otpController,
                keyboardType: TextInputType.number,
                autoFocus: true,
                enableActiveFill: true,
                pinTheme: PinTheme(
                  shape: PinCodeFieldShape.box,
                  borderRadius: BorderRadius.circular(8),
                  fieldHeight: 56,
                  fieldWidth: 48,
                  activeFillColor: AppColors.surface,
                  inactiveFillColor: AppColors.surface,
                  selectedFillColor: AppColors.surface,
                  activeColor: AppColors.primary,
                  inactiveColor: AppColors.divider,
                  selectedColor: AppColors.primary,
                ),
                onCompleted: (code) => _verifyOTP(code),
                onChanged: (value) {},
              ),
              const SizedBox(height: 24),

              // Verify Button
              ElevatedButton(
                onPressed: _isLoading || _otpController.text.length != 6
                    ? null
                    : () => _verifyOTP(_otpController.text),
                child: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation(Colors.white),
                        ),
                      )
                    : const Text('Verify'),
              ),
              const SizedBox(height: 16),

              // Resend Code
              TextButton(
                onPressed: () {
                  // TODO: Implement resend OTP
                },
                child: const Text('Resend Code'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
