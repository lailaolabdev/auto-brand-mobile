class AppConstants {
  AppConstants._();

  // API Configuration
  static const String apiBaseUrl = 'https://90e5200a4d97.ngrok-free.app/api/v1';

  // For Android emulator use: http://10.0.2.2:8080/api/v1
  // For iOS simulator use: http://localhost:8080/api/v1
  // For physical device use: http://YOUR_IP:8080/api/v1
  // For ngrok tunnel use: https://YOUR_NGROK_URL.ngrok-free.app/api/v1

  // Timeouts
  static const Duration connectionTimeout = Duration(seconds: 30);
  static const Duration receiveTimeout = Duration(seconds: 30);

  // Storage Keys
  static const String keyAccessToken = 'access_token';
  static const String keyRefreshToken = 'refresh_token';
  static const String keyUserId = 'user_id';
  static const String keyPhoneNumber = 'phone_number';
  static const String keyCurrentBrandId = 'current_brand_id';

  // Preferences Keys
  static const String keyHasSeenOnboarding = 'has_seen_onboarding';
  static const String keyThemeMode = 'theme_mode';

  // Validation
  static const int phoneMinLength = 10;
  static const int phoneMaxLength = 15;
  static const int otpLength = 6;

  // File Upload
  static const int maxFileSize = 10 * 1024 * 1024; // 10MB
  static const List<String> allowedImageTypes = ['jpg', 'jpeg', 'png'];

  // App Info
  static const String appName = 'Digital Artisan';
  static const String appVersion = '1.0.0';
}

