import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/theme/app_theme.dart';
import 'core/network/dio_client.dart';
import 'core/router/app_router.dart';
import 'features/chat/data/providers/chat_realtime_provider.dart';
import 'core/storage/secure_storage.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize network client
  DioClient().init();

  runApp(const ProviderScope(child: DigitalArtisanApp()));
}

class DigitalArtisanApp extends ConsumerStatefulWidget {
  const DigitalArtisanApp({super.key});

  @override
  ConsumerState<DigitalArtisanApp> createState() => _DigitalArtisanAppState();
}

class _DigitalArtisanAppState extends ConsumerState<DigitalArtisanApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // WebSocket is initialized by MainScaffold when user navigates to home
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // Disconnect WebSocket when app is disposed
    ref.read(chatRealtimeProvider.notifier).disconnect();
    super.dispose();
  }

  bool _goingToBackground = false;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    switch (state) {
      case AppLifecycleState.resumed:
        // App came to foreground - reconnect WebSocket if authenticated
        if (_goingToBackground) {
          _goingToBackground = false;
          _reconnectWebSocket();
        }
        break;
      case AppLifecycleState.paused:
        // App went to background - disconnect to save battery
        // The WebSocket will automatically reconnect when app resumes
        print('App: 📱 Paused - disconnecting WebSocket to save battery');
        _goingToBackground = true;
        ref.read(chatRealtimeProvider.notifier).disconnect();
        break;
      case AppLifecycleState.detached:
        // App is being terminated - disconnect
        print('App: 🔴 Detached - disconnecting WebSocket');
        ref.read(chatRealtimeProvider.notifier).disconnect();
        break;
      default:
        break;
    }
  }

  Future<void> _reconnectWebSocket() async {
    final storage = SecureStorage();
    final isAuthenticated = await storage.isAuthenticated();

    if (isAuthenticated) {
      final chatState = ref.read(chatRealtimeProvider);
      if (!chatState.isConnected) {
        print('App: 📱 Resumed - reconnecting WebSocket...');
        await ref.read(chatRealtimeProvider.notifier).connect();
      } else {
        print('App: Resumed - WebSocket already connected');
      }
    }
  }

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
