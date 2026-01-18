import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/chat/data/providers/chat_realtime_provider.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/verify_otp_screen.dart';
import '../../features/brand/presentation/screens/brand_info_screen.dart';
import '../../features/brand/presentation/screens/brand_edit_screen.dart';
import '../../features/brand/presentation/screens/upload_assets_screen.dart';
import '../../features/brand/presentation/screens/host_images_screen.dart';
import '../../features/dashboard/presentation/screens/dashboard_screen.dart';
import '../../features/orders/presentation/screens/orders_screen.dart';
import '../../features/orders/presentation/screens/order_detail_screen.dart';
import '../../features/conversations/presentation/screens/conversations_screen.dart';
import '../../features/conversations/presentation/screens/conversation_detail_screen.dart';
import '../../features/products/presentation/screens/products_screen.dart';
import '../../features/products/presentation/screens/product_edit_screen.dart';
import '../../features/plans/presentation/screens/plans_dashboard_screen.dart';
import '../../features/plans/presentation/screens/plan_detail_screen.dart';
import '../../features/plans/data/models/content_plan_model.dart';
import '../../features/calendar/presentation/screens/calendar_screen.dart';
import '../../features/settings/presentation/screens/settings_screen.dart';
import '../../features/settings/presentation/screens/connect_accounts_screen.dart';
import '../../features/social/presentation/screens/page_selection_screen.dart';
import '../../features/social/presentation/screens/manage_pages_screen.dart';
import '../../features/post/presentation/screens/post_detail_screen.dart';
import '../../features/post/presentation/screens/post_versions_screen.dart';
import '../../features/content_planning/presentation/screens/planning_intro_screen.dart';
import '../../features/content_planning/presentation/screens/product_selection_screen.dart';
import '../../features/content_planning/presentation/screens/goals_screen.dart';
import '../../features/content_planning/presentation/screens/themes_screen.dart';
import '../../features/content_planning/presentation/screens/timing_screen.dart';
import '../../features/content_planning/presentation/screens/audience_timing_screen.dart';
import '../../features/content_planning/presentation/screens/package_selection_screen.dart';
import '../../features/content_planning/presentation/screens/review_confirm_screen.dart';
import '../../features/content_planning/presentation/screens/generating_screen.dart';
import '../../features/content_planning/presentation/screens/success_screen.dart';
import '../../features/content_planning/presentation/screens/payment_screen.dart';
import '../../features/content_planning/presentation/screens/premium_payment_screen.dart';
import '../../features/content_planning/presentation/screens/post_review_screen.dart';
import '../../features/content_planning/presentation/screens/post_chat_screen.dart';
import '../../features/content_planning/presentation/screens/plan_chat_screen.dart';
import '../../features/content_planning/presentation/screens/guided_discovery_screen.dart';
import '../../features/content_planning/presentation/screens/ai_strategy_screen.dart';
import '../../features/content_planning/data/models/plan_discovery_model.dart';
import '../../features/content_planning/data/models/brand_setup_model.dart';
import '../../features/content_planning/data/constants/packages_data.dart';
import '../../features/instant_post/presentation/screens/instant_post_input_screen.dart';
import '../../features/instant_post/presentation/screens/instant_post_preview_screen.dart';
import '../../features/instant_post/presentation/screens/instant_post_success_screen.dart';
import '../storage/secure_storage.dart';
import '../theme/app_colors.dart';

class AppRouter {
  static final _rootNavigatorKey = GlobalKey<NavigatorState>();
  static final _shellNavigatorKey = GlobalKey<NavigatorState>();

  static final GoRouter router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/login',
    debugLogDiagnostics: true, // Enable debug logging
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
      // NEW: Chat-based plan creation (conversational UI)
      GoRoute(
        path: '/content-planning/chat',
        builder: (context, state) => const PlanChatScreen(),
      ),
      // NEW: Guided discovery flow (AI-guided wizard)
      GoRoute(
        path: '/content-planning/discover',
        builder: (context, state) => const GuidedDiscoveryScreen(),
      ),
      // NEW: AI Strategy screen (shows generated strategy)
      GoRoute(
        path: '/content-planning/strategy',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          final input = extra?['input'] as PlanDiscoveryInput?;
          final options = extra?['options'] as PlanDiscoveryOptions?;
          final brandStatus = extra?['brandStatus'] as BrandSetupStatus?;
          if (input == null) {
            return const Scaffold(
              body: Center(child: Text('Missing discovery input')),
            );
          }
          return AIStrategyScreen(
            input: input, 
            options: options,
            brandStatus: brandStatus,
          );
        },
      ),
      // NEW: Product selection for content planning
      GoRoute(
        path: '/content-planning/products',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          final preSelectedIds = extra?['preSelectedIds'] as List<String>?;
          return ProductSelectionScreen(preSelectedIds: preSelectedIds);
        },
      ),
      GoRoute(
        path: '/content-planning/goals',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          final selectedProductIds = (extra?['selectedProductIds'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ?? [];
          return GoalsScreen(selectedProductIds: selectedProductIds);
        },
      ),
      GoRoute(
        path: '/content-planning/themes',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          final selectedProductIds = (extra?['selectedProductIds'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ?? [];
          final goals = (extra?['goals'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ?? [];
          return ThemesScreen(
            selectedProductIds: selectedProductIds,
            goals: goals,
          );
        },
      ),
      // NEW: Simplified timing screen
      GoRoute(
        path: '/content-planning/timing',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          final selectedProductIds = (extra?['selectedProductIds'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ?? [];
          final goals = (extra?['goals'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ?? [];
          final themes = (extra?['themes'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ?? [];
          return TimingScreen(
            selectedProductIds: selectedProductIds,
            goals: goals,
            themes: themes,
          );
        },
      ),
      // NEW: Posting schedule screen (from AI discovery flow)
      GoRoute(
        path: '/content-planning/posting-schedule',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          final selectedProductIds = (extra?['selectedProductIds'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ?? [];
          final goals = (extra?['goals'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ?? [];
          final themes = (extra?['themes'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ?? [];
          return TimingScreen(
            selectedProductIds: selectedProductIds,
            goals: goals,
            themes: themes,
            description: extra?['description'] as String?,
            discoveryInput: extra?['discoveryInput'] as Map<String, dynamic>?,
            aiStrategy: extra?['aiStrategy'] as Map<String, dynamic>?,
            hasProducts: extra?['hasProducts'] as bool? ?? false,
            productCount: extra?['productCount'] as int? ?? 0,
            hasHostImages: extra?['hasHostImages'] as bool? ?? false,
            hostImageCount: extra?['hostImageCount'] as int? ?? 0,
          );
        },
      ),
      // Legacy audience/timing screen (kept for backwards compatibility)
      GoRoute(
        path: '/content-planning/audience',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          final goals = extra?['goals'] as List<String>? ?? [];
          final themes = extra?['themes'] as List<String>? ?? [];
          return AudienceTimingScreen(goals: goals, themes: themes);
        },
      ),
      // Legacy packages screen (kept for backwards compatibility)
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
          final selectedProductIds = (extra?['selectedProductIds'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ?? [];
          final goals = (extra?['goals'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ?? [];
          final themes = (extra?['themes'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ?? [];
          final audience = extra?['audience'] as String? ?? '';
          final times = (extra?['times'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ?? [];
          final package =
              extra?['package'] as ContentPackage? ?? contentPackages[0];
          final price = extra?['price'] as double? ?? 0.0;
          final isFreeTriel = extra?['isFreeTriel'] as bool? ?? false;
          final currency = extra?['currency'] as String? ?? 'LAK';
          final currencySymbol = extra?['currencySymbol'] as String? ?? '₭';
          return ReviewConfirmScreen(
            selectedProductIds: selectedProductIds,
            goals: goals,
            themes: themes,
            audience: audience,
            times: times,
            package: package,
            price: price,
            isFreeTriel: isFreeTriel,
            currency: currency,
            currencySymbol: currencySymbol,
          );
        },
      ),
      // Payment screen route
      GoRoute(
        path: '/content-planning/payment',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          final selectedProductIds = (extra?['selectedProductIds'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ?? [];
          final goals = (extra?['goals'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ?? [];
          final themes = (extra?['themes'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ?? [];
          final audience = extra?['audience'] as String? ?? '';
          final times = (extra?['times'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ?? [];
          final package =
              extra?['package'] as ContentPackage? ?? contentPackages[0];
          final price = extra?['price'] as double? ?? 0.0;
          final currency = extra?['currency'] as String? ?? 'LAK';
          final currencySymbol = extra?['currencySymbol'] as String? ?? '₭';
          return PaymentScreen(
            selectedProductIds: selectedProductIds,
            goals: goals,
            themes: themes,
            audience: audience,
            times: times,
            package: package,
            price: price,
            currency: currency,
            currencySymbol: currencySymbol,
          );
        },
      ),
      // NEW: Premium payment screen (modern checkout experience)
      GoRoute(
        path: '/content-planning/premium-payment',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          final selectedProductIds = (extra?['selectedProductIds'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ?? [];
          final goals = (extra?['goals'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ?? [];
          final themes = (extra?['themes'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ?? [];
          final duration = extra?['duration'] as String? ?? '7_days';
          final frequency = extra?['frequency'] as String? ?? 'light';
          final totalPosts = extra?['totalPosts'] as int? ?? 7;
          final totalPrice = (extra?['totalPrice'] as num?)?.toDouble() ?? 0.0;
          final isFree = extra?['isFree'] as bool? ?? false;
          final postingTimes = (extra?['postingTimes'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ?? ['19:00'];
          final description = extra?['description'] as String?;
          
          // Content Mix Strategy (percentage-based distribution from AI)
          Map<String, int>? contentMix;
          if (extra?['contentMix'] != null) {
            contentMix = Map<String, int>.from(
              (extra!['contentMix'] as Map).map(
                (key, value) => MapEntry(key.toString(), (value as num).toInt()),
              ),
            );
          }
          
          // Discovery Flow Context (for persona-aware AI prompts)
          final personaId = extra?['personaId'] as String?;
          final userIntro = extra?['userIntro'] as String?;
          final successGoalId = extra?['successGoalId'] as String?;
          final comfortLevelId = extra?['comfortLevelId'] as String?;
          final visualStyleId = extra?['visualStyleId'] as String?;
          
          return PremiumPaymentScreen(
            selectedProductIds: selectedProductIds,
            goals: goals,
            themes: themes,
            duration: duration,
            frequency: frequency,
            totalPosts: totalPosts,
            totalPrice: totalPrice,
            isFree: isFree,
            postingTimes: postingTimes,
            description: description,
            contentMix: contentMix, // Percentage-based distribution from AI strategy
            // Discovery Flow Context
            personaId: personaId,
            userIntro: userIntro,
            successGoalId: successGoalId,
            comfortLevelId: comfortLevelId,
            visualStyleId: visualStyleId,
          );
        },
      ),
      GoRoute(
        path: '/content-planning/generating',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          final selectedProductIds = (extra?['selectedProductIds'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ?? [];
          final goals = (extra?['goals'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ?? [];
          final themes = (extra?['themes'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ?? [];
          final audience = extra?['audience'] as String? ?? extra?['description'] as String? ?? '';
          
          // Support both 'times' (legacy) and 'postingTimes' (new discovery flow)
          var times = (extra?['times'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList();
          if (times == null || times.isEmpty) {
            times = (extra?['postingTimes'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ?? ['19:00']; // Default to 7 PM
          }
          
          // Support both 'package' object (legacy) and 'duration'+'totalPosts' (new discovery flow)
          ContentPackage package;
          if (extra?['package'] != null && extra?['package'] is ContentPackage) {
            package = extra!['package'] as ContentPackage;
          } else {
            // Build package from new discovery flow params
            final duration = extra?['duration'] as String? ?? '7_days';
            final totalPosts = extra?['totalPosts'] as int? ?? 7;
            final frequency = extra?['frequency'] as String? ?? 'light';
            final isFree = extra?['isFree'] as bool? ?? false;
            
            // Calculate duration days from duration ID
            int durationDays;
            String durationName;
            switch (duration) {
              case '1_day':
                durationDays = 1;
                durationName = '1 Day';
                break;
              case '3_days':
                durationDays = 3;
                durationName = '3 Days';
                break;
              case '7_days':
                durationDays = 7;
                durationName = '1 Week';
                break;
              case '30_days':
              case '1_month':
                durationDays = 30;
                durationName = '1 Month';
                break;
              default:
                durationDays = 7;
                durationName = '1 Week';
            }
            
            package = ContentPackage(
              id: duration,
              name: '$durationName $frequency',
              icon: frequency == 'light' ? '🌱' : frequency == 'medium' ? '⚡' : '🔥',
              durationDays: durationDays,
              postsCount: totalPosts,
              description: '$totalPosts posts over $durationName',
              price: isFree ? 'FREE' : 'Paid',
              isFree: isFree,
              features: ['$totalPosts AI-generated posts', 'Automated scheduling'],
            );
          }
          
          // Discovery Flow Context (for persona-aware AI prompts)
          final personaId = extra?['personaId'] as String?;
          final userIntro = extra?['userIntro'] as String?;
          final successGoalId = extra?['successGoalId'] as String?;
          final comfortLevelId = extra?['comfortLevelId'] as String?;
          final visualStyleId = extra?['visualStyleId'] as String?;
          
          // Content Mix Strategy (percentage-based distribution from AI)
          Map<String, int>? contentMix;
          if (extra?['contentMix'] != null) {
            contentMix = Map<String, int>.from(
              (extra!['contentMix'] as Map).map(
                (key, value) => MapEntry(key.toString(), (value as num).toInt()),
              ),
            );
          }
          
          return GeneratingScreen(
            selectedProductIds: selectedProductIds,
            goals: goals,
            themes: themes,
            audience: audience,
            times: times,
            package: package,
            contentMix: contentMix, // Percentage-based distribution from AI strategy
            // Discovery Flow Context
            personaId: personaId,
            userIntro: userIntro,
            successGoalId: successGoalId,
            comfortLevelId: comfortLevelId,
            visualStyleId: visualStyleId,
          );
        },
      ),
      GoRoute(
        path: '/content-planning/success',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          final postsGenerated = extra?['postsGenerated'] as int? ?? 0;
          final packageName = extra?['packageName'] as String? ?? 'Content';
          final planId = extra?['planId'] as String?;
          return SuccessScreen(
            postsGenerated: postsGenerated,
            packageName: packageName,
            planId: planId,
          );
        },
      ),
      // Post Review Screen - Review and approve generated posts
      GoRoute(
        path: '/content-planning/review/:planId',
        builder: (context, state) {
          final planId = state.pathParameters['planId'] ?? '';
          final extra = state.extra as Map<String, dynamic>?;
          final postsGenerated = extra?['postsGenerated'] as int? ?? 0;
          final packageName = extra?['packageName'] as String? ?? 'Content';
          return PostReviewScreen(
            planId: planId,
            postsGenerated: postsGenerated,
            packageName: packageName,
          );
        },
      ),

      // Detail Routes BEFORE ShellRoute to avoid conflicts
      // Order Detail Route
      GoRoute(
        path: '/order/:id',
        builder: (context, state) {
          final orderId = state.pathParameters['id'] ?? '';
          return OrderDetailScreen(orderId: orderId);
        },
      ),

      // Conversation Detail Route
      GoRoute(
        path: '/chat/:id',
        builder: (context, state) {
          final conversationId = state.pathParameters['id'] ?? '';
          return ConversationDetailScreen(conversationId: conversationId);
        },
      ),

      // Products Routes
      GoRoute(
        path: '/products',
        builder: (context, state) => const ProductsScreen(),
      ),

      // Host Images Route
      GoRoute(
        path: '/host-images',
        builder: (context, state) => const HostImagesScreen(),
      ),

      // Connect Accounts Route
      GoRoute(
        path: '/connect-accounts',
        builder: (context, state) => const ConnectAccountsScreen(),
      ),

      // Social Page Selection Route
      GoRoute(
        path: '/social/select-pages',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          final accessToken = extra?['accessToken'] as String? ?? '';
          final userName = extra?['userName'] as String?;
          return PageSelectionScreen(
            accessToken: accessToken,
            userName: userName,
          );
        },
      ),

      // Social Manage Pages Route
      GoRoute(
        path: '/social/manage-pages',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          final platform = extra?['platform'] as String? ?? 'all';
          return ManagePagesScreen(platform: platform);
        },
      ),
      GoRoute(
        path: '/products/new',
        builder: (context, state) => const ProductEditScreen(),
      ),
      GoRoute(
        path: '/products/:id/edit',
        builder: (context, state) {
          final productId = state.pathParameters['id'] ?? '';
          return ProductEditScreen(productId: productId);
        },
      ),

      // Plan Detail Route
      GoRoute(
        path: '/plans/:id',
        builder: (context, state) {
          final extra = state.extra as ContentPlanModel?;
          if (extra == null) {
            return const Scaffold(
              body: Center(child: Text('Plan not found')),
            );
          }
          return PlanDetailScreen(plan: extra);
        },
      ),

      // Calendar Route
      GoRoute(
        path: '/calendar',
        builder: (context, state) => const CalendarScreen(),
      ),

      // Post Detail Route
      GoRoute(
        path: '/post/:id',
        builder: (context, state) {
          final postId = state.pathParameters['id'] ?? '';
          return PostDetailScreen(postId: postId);
        },
      ),

      // Post Chat Screen - Chat-based content regeneration
      GoRoute(
        path: '/post/:id/chat',
        builder: (context, state) {
          final postId = state.pathParameters['id'] ?? '';
          return PostChatScreen(postId: postId);
        },
      ),

      // Post Versions Screen - View and select from all generated versions
      GoRoute(
        path: '/post/:id/versions',
        builder: (context, state) {
          final postId = state.pathParameters['id'] ?? '';
          return PostVersionsScreen(postId: postId);
        },
      ),

      // Instant Post Routes (Quick AI content generation and posting)
      GoRoute(
        path: '/instant-post/input',
        builder: (context, state) => const InstantPostInputScreen(),
      ),
      GoRoute(
        path: '/instant-post/preview',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          return InstantPostPreviewScreen(
            sessionId: extra?['sessionId'] ?? '',
            generatedText: extra?['generatedText'] ?? '',
            generatedHashtags: List<String>.from(extra?['generatedHashtags'] ?? []),
            imageUrl: extra?['imageUrl'],
            imageUrls: extra?['imageUrls'] != null 
                ? List<String>.from(extra?['imageUrls']) 
                : null,
            imageDescription: extra?['imageDescription'],
            connectionId: extra?['connectionId'],
            pageName: extra?['pageName'],
          );
        },
      ),
      GoRoute(
        path: '/instant-post/success',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          return InstantPostSuccessScreen(
            postUrl: extra?['postUrl'],
            externalPostId: extra?['externalPostId'],
            pageName: extra?['pageName'],
          );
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

      // Main App with Bottom Navigation (5 tabs)
      ShellRoute(
        navigatorKey: _shellNavigatorKey,
        builder: (context, state, child) {
          return MainScaffold(child: child);
        },
        routes: [
          // Tab 1: Home (Dashboard)
          GoRoute(
            path: '/home',
            builder: (context, state) => const DashboardScreen(),
          ),
          // Tab 2: Orders
          GoRoute(
            path: '/orders',
            builder: (context, state) => const OrdersScreen(),
          ),
          // Tab 3: Chats (AI Conversations)
          GoRoute(
            path: '/chats',
            builder: (context, state) => const ConversationsScreen(),
          ),
          // Tab 4: Content
          GoRoute(
            path: '/content',
            builder: (context, state) => const PlansDashboardScreen(),
          ),
          // Tab 5: More (Settings)
          GoRoute(
            path: '/more',
            builder: (context, state) => const SettingsScreen(),
          ),
        ],
      ),
    ],
  );
}

// Main scaffold with bottom navigation - 5 tabs
class MainScaffold extends ConsumerStatefulWidget {
  final Widget child;

  const MainScaffold({super.key, required this.child});

  @override
  ConsumerState<MainScaffold> createState() => _MainScaffoldState();
}

class _MainScaffoldState extends ConsumerState<MainScaffold> {
  int _currentIndex = 0;
  bool _wsInitialized = false;

  @override
  void initState() {
    super.initState();
    // Initialize WebSocket when MainScaffold is first built
    // This happens after user is authenticated and navigates to home
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initWebSocket();
    });
  }

  Future<void> _initWebSocket() async {
    if (_wsInitialized) return; // Only init once
    _wsInitialized = true;

    print('MainScaffold: Initializing WebSocket...');
    // connect() will trigger _init() which automatically loads unread summary
    // No need to call loadUnreadSummary() separately - it's done in ChatRealtimeNotifier._init()
    await ref.read(chatRealtimeProvider.notifier).connect();
  }

  void _onTap(int index) {
    setState(() => _currentIndex = index);
    switch (index) {
      case 0:
        context.go('/home');
        break;
      case 1:
        context.go('/orders');
        break;
      case 2:
        context.go('/chats');
        break;
      case 3:
        context.go('/content');
        break;
      case 4:
        context.go('/more');
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final path = GoRouterState.of(context).uri.path;
    if (path == '/home') {
      _currentIndex = 0;
    } else if (path == '/orders') {
      _currentIndex = 1;
    } else if (path == '/chats') {
      _currentIndex = 2;
    } else if (path == '/content') {
      _currentIndex = 3;
    } else if (path == '/more') {
      _currentIndex = 4;
    }

    // Get unread count from Riverpod
    final unreadCount = ref.watch(totalUnreadProvider);

    return Scaffold(
      body: widget.child,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: _onTap,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: AppColors.primary,
        unselectedItemColor: AppColors.textSecondary,
        items: [
          const BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home),
            label: 'Home',
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.receipt_long_outlined),
            activeIcon: Icon(Icons.receipt_long),
            label: 'Orders',
          ),
          // Chats with unread badge
          BottomNavigationBarItem(
            icon: _buildChatIcon(Icons.chat_bubble_outline, unreadCount),
            activeIcon: _buildChatIcon(Icons.chat_bubble, unreadCount),
            label: 'Chats',
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.auto_awesome_outlined),
            activeIcon: Icon(Icons.auto_awesome),
            label: 'Content',
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.more_horiz),
            activeIcon: Icon(Icons.more_horiz),
            label: 'More',
          ),
        ],
      ),
    );
  }

  Widget _buildChatIcon(IconData icon, int unreadCount) {
    if (unreadCount == 0) {
      return Icon(icon);
    }

    return Badge(
      label: Text(
        unreadCount > 99 ? '99+' : '$unreadCount',
        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
      ),
      child: Icon(icon),
    );
  }
}
