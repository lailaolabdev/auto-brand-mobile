import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/theme/app_theme.dart';
import 'core/network/dio_client.dart';
import 'core/router/app_router.dart';

void main() {
  // Initialize network client
  DioClient().init();

  runApp(const ProviderScope(child: DigitalArtisanApp()));
}

class DigitalArtisanApp extends StatelessWidget {
  const DigitalArtisanApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Digital Artisan',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      routerConfig: AppRouter.router,
    );
  }
}
