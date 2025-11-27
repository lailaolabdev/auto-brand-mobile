import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:dio/dio.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../shared/widgets/app_snackbar.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _sendOTP() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final dio = DioClient().dio;
      await dio.post(
        '/auth/request-otp',
        data: {'phone_number': _phoneController.text.trim()},
      );

      if (mounted) {
        context.push('/verify-otp?phone=${_phoneController.text.trim()}');
      }
    } on DioException catch (e) {
      // Log technical details
      print('ERROR - OTP Request Failed: ${e.type}');
      print('Response: ${e.response?.data}');

      if (mounted) {
        String message = 'Unable to send verification code. Please try again.';

        if (e.type == DioExceptionType.connectionError) {
          message = 'No internet connection. Please check your network.';
        } else if (e.response?.statusCode == 429) {
          message = 'Too many attempts. Please try again later.';
        } else if (e.response?.statusCode == 400) {
          message = 'Invalid phone number. Please check and try again.';
        }

        AppSnackBar.showError(context, message);
      }
    } catch (e) {
      print('UNEXPECTED ERROR: $e');
      if (mounted) {
        AppSnackBar.showError(
          context,
          'Something went wrong. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 60),

                // Logo/Icon
                Icon(Icons.auto_awesome, size: 80, color: AppColors.primary),
                const SizedBox(height: 24),

                // Title
                Text(
                  'Digital Artisan',
                  style: AppTextStyles.h1,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),

                Text(
                  'Automated Brand Social Media',
                  style: AppTextStyles.body.copyWith(
                    color: AppColors.textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 60),

                // Phone Input
                Text('Phone Number', style: AppTextStyles.caption),
                const SizedBox(height: 8),

                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    hintText: '+1234567890',
                    prefixIcon: Icon(Icons.phone, color: AppColors.primary),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter your phone number';
                    }
                    if (value.length < 10) {
                      return 'Phone number must be at least 10 digits';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 24),

                // Send Code Button
                ElevatedButton(
                  onPressed: _isLoading ? null : _sendOTP,
                  child: _isLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation(Colors.white),
                          ),
                        )
                      : const Text('Send Code'),
                ),
                const SizedBox(height: 24),

                // Info text
                Text(
                  'We\'ll send you a verification code via SMS',
                  style: AppTextStyles.small,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
