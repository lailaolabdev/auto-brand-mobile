import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/verify_otp_screen.dart';
import '../../features/brand/presentation/screens/brand_info_screen.dart';
import '../../features/brand/presentation/screens/brand_edit_screen.dart';
import '../../features/brand/presentation/screens/upload_assets_screen.dart';
import '../../features/plans/presentation/screens/plans_dashboard_screen.dart';
import '../../features/plans/presentation/screens/plan_detail_screen.dart';
import '../../features/plans/data/models/content_plan_model.dart';
import '../../features/calendar/presentation/screens/calendar_screen.dart';
import '../../features/assets/presentation/screens/assets_screen.dart';
import '../../features/settings/presentation/screens/settings_screen.dart';
import '../../features/post/presentation/screens/post_detail_screen.dart';
import '../../features/content_planning/presentation/screens/planning_intro_screen.dart';
import '../../features/content_planning/presentation/screens/goals_screen.dart';
import '../../features/content_planning/presentation/screens/themes_screen.dart';
import '../../features/content_planning/presentation/screens/audience_timing_screen.dart';
import '../../features/content_planning/presentation/screens/package_selection_screen.dart';
import '../../features/content_planning/presentation/screens/review_confirm_screen.dart';
import '../../features/content_planning/presentation/screens/generating_screen.dart';
import '../../features/content_planning/presentation/screens/success_screen.dart';
import '../../features/content_planning/data/constants/packages_data.dart';
import '../storage/secure_storage.dart';

class AppRouter {
  static final _rootNavigatorKey = GlobalKey<NavigatorState>();
  static final _shellNavigatorKey = GlobalKey<NavigatorState>();

  static final GoRouter router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/login',
    redirect: (context, state) async {
      final storage = SecureStorage();
      final isAuthenticated = await storage.isAuthenticated();
      final path = state.uri.path;

      // If not authenticated and not on auth pages, redirect to login
      if (!isAuthenticated &&
          !path.startsWith('/login') &&
          !path.startsWith('/verify-otp')) {
        return '/login';
      }

      // If authenticated and on auth pages, redirect to home
      if (isAuthenticated &&
          (path.startsWith('/login') || path.startsWith('/verify-otp'))) {
        return '/home';
      }

      return null;
    },
    routes: [
      // Auth Routes
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(
        path: '/verify-otp',
        builder: (context, state) {
          final phoneNumber = state.uri.queryParameters['phone'] ?? '';
          return VerifyOtpScreen(phoneNumber: phoneNumber);
        },
      ),

      // Onboarding Routes
      GoRoute(
        path: '/onboarding/brand-info',
        builder: (context, state) => const BrandInfoScreen(),
      ),
      GoRoute(
        path: '/onboarding/upload-assets',
        builder: (context, state) {
          final brandId = state.uri.queryParameters['brandId'] ?? '';
          return UploadAssetsScreen(brandId: brandId);
        },
      ),

      // Content Planning Wizard Routes
      GoRoute(
        path: '/content-planning/intro',
        builder: (context, state) => const PlanningIntroScreen(),
      ),
      GoRoute(
        path: '/content-planning/goals',
        builder: (context, state) => const GoalsScreen(),
      ),
      GoRoute(
        path: '/content-planning/themes',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          final goals = extra?['goals'] as List<String>? ?? [];
          return ThemesScreen(goals: goals);
        },
      ),
      GoRoute(
        path: '/content-planning/audience',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          final goals = extra?['goals'] as List<String>? ?? [];
          final themes = extra?['themes'] as List<String>? ?? [];
          return AudienceTimingScreen(goals: goals, themes: themes);
        },
      ),
      GoRoute(
        path: '/content-planning/packages',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          final goals = extra?['goals'] as List<String>? ?? [];
          final themes = extra?['themes'] as List<String>? ?? [];
          final audience = extra?['audience'] as String? ?? '';
          final times = extra?['times'] as List<String>? ?? [];
          return PackageSelectionScreen(
            goals: goals,
            themes: themes,
            audience: audience,
            times: times,
          );
        },
      ),
      GoRoute(
        path: '/content-planning/review',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          final goals = extra?['goals'] as List<String>? ?? [];
          final themes = extra?['themes'] as List<String>? ?? [];
          final audience = extra?['audience'] as String? ?? '';
          final times = extra?['times'] as List<String>? ?? [];
          final package =
              extra?['package'] as ContentPackage? ?? contentPackages[0];
          return ReviewConfirmScreen(
            goals: goals,
            themes: themes,
            audience: audience,
            times: times,
            package: package,
          );
        },
      ),
      GoRoute(
        path: '/content-planning/generating',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          final goals = extra?['goals'] as List<String>? ?? [];
          final themes = extra?['themes'] as List<String>? ?? [];
          final audience = extra?['audience'] as String? ?? '';
          final times = extra?['times'] as List<String>? ?? [];
          final package =
              extra?['package'] as ContentPackage? ?? contentPackages[0];
          return GeneratingScreen(
            goals: goals,
            themes: themes,
            audience: audience,
            times: times,
            package: package,
          );
        },
      ),
      GoRoute(
        path: '/content-planning/success',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          final postsGenerated = extra?['postsGenerated'] as int? ?? 0;
          final packageName = extra?['packageName'] as String? ?? 'Content';
          return SuccessScreen(
            postsGenerated: postsGenerated,
            packageName: packageName,
          );
        },
      ),

      // Main App with Bottom Navigation
      ShellRoute(
        navigatorKey: _shellNavigatorKey,
        builder: (context, state, child) {
          return MainScaffold(child: child);
        },
        routes: [
          GoRoute(
            path: '/home',
            builder: (context, state) => const PlansDashboardScreen(),
          ),
          GoRoute(
            path: '/calendar',
            builder: (context, state) => const CalendarScreen(),
          ),
          GoRoute(
            path: '/assets',
            builder: (context, state) => const AssetsScreen(),
          ),
          GoRoute(
            path: '/more',
            builder: (context, state) => const SettingsScreen(),
          ),
        ],
      ),

      // Plan Detail Route
      GoRoute(
        path: '/plans/:id',
        builder: (context, state) {
          final extra = state.extra as ContentPlanModel?;
          if (extra == null) {
            // Fallback if no extra data provided
            return const Scaffold(
              body: Center(child: Text('Plan not found')),
            );
          }
          return PlanDetailScreen(plan: extra);
        },
      ),

      // Detail Routes
      GoRoute(
        path: '/post/:id',
        builder: (context, state) {
          final postId = state.pathParameters['id'] ?? '';
          return PostDetailScreen(postId: postId);
        },
      ),

      // Brand Edit Route
      GoRoute(
        path: '/brand/:id/edit',
        builder: (context, state) {
          final brandId = state.pathParameters['id'] ?? '';
          return BrandEditScreen(brandId: brandId);
        },
      ),
    ],
  );
}

// Main scaffold with bottom navigation
class MainScaffold extends StatefulWidget {
  final Widget child;

  const MainScaffold({super.key, required this.child});

  @override
  State<MainScaffold> createState() => _MainScaffoldState();
}

class _MainScaffoldState extends State<MainScaffold> {
  int _currentIndex = 0;

  void _onTap(int index) {
    setState(() => _currentIndex = index);
    switch (index) {
      case 0:
        context.go('/home');
        break;
      case 1:
        context.go('/calendar');
        break;
      case 2:
        context.go('/assets');
        break;
      case 3:
        context.go('/more');
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final path = GoRouterState.of(context).uri.path;
    if (path == '/home') {
      _currentIndex = 0;
    } else if (path == '/calendar') {
      _currentIndex = 1;
    } else if (path == '/assets') {
      _currentIndex = 2;
    } else if (path == '/more') {
      _currentIndex = 3;
    }

    return Scaffold(
      body: widget.child,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: _onTap,
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.dashboard_outlined),
            activeIcon: Icon(Icons.dashboard),
            label: 'Plans',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.calendar_today_outlined),
            activeIcon: Icon(Icons.calendar_today),
            label: 'Calendar',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.photo_library_outlined),
            activeIcon: Icon(Icons.photo_library),
            label: 'Assets',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.more_horiz),
            activeIcon: Icon(Icons.more_horiz),
            label: 'More',
          ),
        ],
      ),
    );
  }
}
