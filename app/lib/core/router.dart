import '../screens/more/appearance_screen.dart';
import '../widgets/common/content_frame.dart';
import '../screens/more/widget_decor_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/auth_provider.dart';
import 'pending_route.dart';
import '../screens/splash_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/register_screen.dart';
import '../screens/auth/social_signup_screen.dart';
import '../screens/couple/couple_connect_screen.dart';
import '../screens/main_shell.dart';
import '../screens/home/home_screen.dart';
import '../screens/chat/chat_screen.dart';
import '../screens/calendar/calendar_screen.dart';
import '../screens/memories/memories_screen.dart';
import '../screens/more/more_screen.dart';
import '../screens/photo/photo_map_screen.dart';
import '../providers/fight_provider.dart';
import '../screens/fight/fight_list_screen.dart';
import '../screens/fight/fight_write_screen.dart';
import '../providers/letter_provider.dart';
import '../screens/letter/letter_list_screen.dart';
import '../screens/letter/letter_write_screen.dart';
import '../screens/letter/letter_read_screen.dart';
import '../screens/fortune/fortune_screen.dart';
import '../screens/home/anniversary_screen.dart';
import '../screens/notification/notification_screen.dart';
import '../screens/wishlist/wishlist_screen.dart';
import '../screens/diary/diary_screen.dart';
import '../screens/question/question_screen.dart';
import '../screens/doodle/doodle_canvas_screen.dart';
import '../screens/doodle/doodle_history_screen.dart';

/// 푸시 알림 등에서 네비게이션 접근용 글로벌 키
final rootNavigatorKey = GlobalKey<NavigatorState>();

/// 위젯 진입 경로 상태는 [pending_route.dart] 로 분리(로그아웃 시 누수 차단).

/// 각 탭 브랜치 네비게이터 키 (탭 전환 시 Navigator.push 화면 pop 용)
final shellBranchKeys = <int, GlobalKey<NavigatorState>>{
  0: GlobalKey<NavigatorState>(debugLabel: 'home'),
  1: GlobalKey<NavigatorState>(debugLabel: 'chat'),
  2: GlobalKey<NavigatorState>(debugLabel: 'calendar'),
  3: GlobalKey<NavigatorState>(debugLabel: 'feed'),
};

final routerProvider = Provider<GoRouter>((ref) {
  // Use a listenable to trigger redirects when auth changes
  final authNotifier = _AuthChangeNotifier(ref);
  ref.onDispose(() => authNotifier.dispose());

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/splash',
    debugLogDiagnostics: true,
    refreshListenable: authNotifier,
    redirect: (context, state) {
      final authState = ref.read(authProvider);
      final status = authState.status;
      final isLoggedIn = status == AuthStatus.authenticated;
      // 커플이 하나라도 있으면(상대가 아직 연결 전이어도) 메인에 들어갈 수 있다.
      final hasCouple =
          authState.user?.coupleId != null ||
          (authState.user?.isCoupleComplete ?? false) ||
          (authState.user?.hasExistingCoupleData ?? false);
      // 소셜 신규 가입 진행 중인지. socialLogin 이 needsSignup 응답을 받으면
      // 이 값이 set 되고 _AuthChangeNotifier 가 redirect 를 재평가시킨다.
      final pendingSocialSignup = authState.pendingSocialSignup != null;
      final currentPath = state.matchedLocation;

      // 위젯/소셜 로그인 등에서 들어오는 외부 스킴(hmlove://..., kakao{key}://oauth).
      // 매칭 라우트가 없으면 GoException 이 나므로 안전한 경로로 변환.
      //
      // 핵심: 인증이 아직 안 풀린 상태에서 target 경로로 바로 가버리면
      //   1) /target 으로 navigate 후
      //   2) redirect 가 다시 돌아 status=initial 로 인해 /splash 로 끌고감
      //   3) auth 풀린 뒤 currentPath='/splash' → '/home' 으로 ff
      // 이 race 를 피하려고 pending 으로 저장해두고 splash 에 머무름.
      // 인증이 풀린 뒤 (아래 splash → home 분기) consumePendingWidgetRoute() 로
      // pending 이 있으면 그 쪽으로 직접 보낸다.
      final scheme = state.uri.scheme;
      if (scheme.isNotEmpty && scheme != 'http' && scheme != 'https') {
        final target = state.uri.host.isNotEmpty
            ? state.uri.host
            : (state.uri.pathSegments.isNotEmpty
                  ? state.uri.pathSegments.first
                  : '');
        final widgetTarget = switch (target) {
          'calendar' => '/calendar',
          'doodle' => '/doodle',
          'home' => '/home',
          'feed' => '/feed',
          'more' => '/home',
          'chat' => '/chat',
          'letter' => '/letter',
          'question' => '/question',
          'wishlist' => '/wishlist',
          'diary' => '/diary',
          'fortune' => '/fortune',
          'anniversary' => '/anniversary',
          'photo-map' => '/photo-map',
          _ => null,
        };
        if (widgetTarget != null) {
          if (isLoggedIn && hasCouple) {
            // 이미 인증된 warm/foreground 진입 → 바로 target 으로.
            return widgetTarget;
          }
          // 인증 아직 안 풀림 → pending 으로 저장하고 splash 에 대기.
          setPendingWidgetRoute(widgetTarget);
          return '/splash';
        }
        // 카카오 OAuth 콜백 등 알 수 없는 스킴.
        return pendingSocialSignup ? '/social-signup' : '/splash';
      }

      // While still checking auth (initial), stay on splash
      if (status == AuthStatus.initial) {
        if (currentPath == '/splash') return null;
        return '/splash';
      }

      // Auth resolved — if still on splash, navigate to the right place
      if (currentPath == '/splash') {
        if (!isLoggedIn) {
          return pendingSocialSignup ? '/social-signup' : '/login';
        }
        if (!hasCouple) return '/couple-connect';
        // 위젯 진입에서 누적된 pending 이 있으면 그쪽 우선.
        final pending = consumePendingWidgetRoute();
        if (pending != null) return pending;
        return '/home';
      }

      // 소셜 신규 가입 진행 중이면 무조건 가입 화면으로. iOS scene/deep-link 가
      // LoginScreen 을 unmount 시켜 context.push 가 안 먹는 경우에도 라우터가 복구.
      if (!isLoggedIn && pendingSocialSignup) {
        if (currentPath == '/social-signup') return null;
        return '/social-signup';
      }

      // If not authenticated, redirect to login (except register/social-signup)
      if (!isLoggedIn) {
        if (currentPath == '/login' ||
            currentPath == '/register' ||
            currentPath == '/social-signup') {
          return null;
        }
        return '/login';
      }

      // If authenticated but no couple, redirect to couple-connect
      if (isLoggedIn && !hasCouple) {
        if (currentPath == '/couple-connect') return null;
        return '/couple-connect';
      }

      // If authenticated with couple and on auth pages, redirect to home.
      // splash 가 아닌 경로(/login → 로그인 성공 등)에서도 위젯 pending 이
      // 남아있으면 우선 그쪽으로 — 안 그러면 다음 세션까지 누수.
      if (isLoggedIn &&
          hasCouple &&
          (currentPath == '/login' ||
              currentPath == '/register' ||
              currentPath == '/couple-connect')) {
        final pending = consumePendingWidgetRoute();
        if (pending != null) return pending;
        return '/home';
      }

      return null;
    },
    routes: [
      // Splash
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),

      // Auth routes
      GoRoute(
        path: '/login',
        builder: (context, state) => const ContentFrame(child: LoginScreen()),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) =>
            const ContentFrame(child: RegisterScreen()),
      ),
      GoRoute(
        path: '/social-signup',
        builder: (context, state) =>
            const ContentFrame(child: SocialSignupScreen()),
      ),

      // Couple connect
      GoRoute(
        path: '/couple-connect',
        builder: (context, state) =>
            const ContentFrame(child: CoupleConnectScreen()),
      ),

      // Photo Map
      GoRoute(
        path: '/photo-map',
        builder: (context, state) => const PhotoMapScreen(),
      ),

      // Fight routes
      GoRoute(
        path: '/fight',
        builder: (context, state) =>
            const ContentFrame(child: FightListScreen()),
      ),
      GoRoute(
        path: '/fight/write',
        builder: (context, state) => ContentFrame(
          child: FightWriteScreen(
            fight: state.extra is Fight ? state.extra as Fight : null,
          ),
        ),
      ),

      // Letter routes
      GoRoute(
        path: '/letter',
        builder: (context, state) =>
            const ContentFrame(child: LetterListScreen()),
      ),
      GoRoute(
        path: '/letter/write',
        builder: (context, state) => ContentFrame(
          child: LetterWriteScreen(
            letter: state.extra is Letter ? state.extra as Letter : null,
          ),
        ),
      ),
      GoRoute(
        path: '/letter/:id',
        builder: (context, state) => ContentFrame(
          child: LetterReadScreen(letterId: state.pathParameters['id']!),
        ),
      ),

      // Fortune
      GoRoute(
        path: '/fortune',
        builder: (context, state) => const ContentFrame(child: FortuneScreen()),
      ),

      // Anniversary
      GoRoute(
        path: '/anniversary',
        builder: (context, state) =>
            const ContentFrame(child: AnniversaryScreen()),
      ),

      // Notifications
      GoRoute(
        path: '/widget-decor',
        builder: (context, state) =>
            const ContentFrame(child: WidgetDecorScreen()),
      ),
      GoRoute(
        path: '/appearance',
        builder: (context, state) =>
            const ContentFrame(child: AppearanceScreen()),
      ),
      GoRoute(
        path: '/notifications',
        builder: (context, state) =>
            const ContentFrame(child: NotificationScreen()),
      ),

      // Wishlist
      GoRoute(
        path: '/wishlist',
        builder: (context, state) =>
            const ContentFrame(child: WishlistScreen()),
      ),

      // Diary
      GoRoute(
        path: '/diary',
        builder: (context, state) => const ContentFrame(child: DiaryScreen()),
      ),

      // Question
      GoRoute(
        path: '/question',
        builder: (context, state) =>
            const ContentFrame(child: QuestionScreen()),
      ),

      // 우리 (설정). 탭이 아니라 오늘 화면의 내 얼굴에서 연다.
      GoRoute(
        path: '/more',
        builder: (context, state) => const ContentFrame(child: MoreScreen()),
      ),

      // Main Shell with bottom navigation
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return MainShell(navigationShell: navigationShell);
        },
        branches: [
          // 홈 branch — /doodle 도 여기 안에 둬서 위젯으로 진입해도 탭바 유지 +
          // 다른 탭으로 이동 가능 + 백버튼/홈 탭으로 자연스럽게 빠져나옴.
          StatefulShellBranch(
            navigatorKey: shellBranchKeys[0]!,
            initialLocation: '/home',
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, state) => const ContentFrame(
                  maxWidth: WideLayout.twoPaneContent,
                  child: HomeScreen(),
                ),
              ),
              GoRoute(
                path: '/doodle',
                builder: (context, state) =>
                    const ContentFrame(child: DoodleHistoryScreen()),
              ),
              GoRoute(
                path: '/doodle/canvas',
                builder: (context, state) =>
                    const ContentFrame(child: DoodleCanvasScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: shellBranchKeys[1]!,
            routes: [
              GoRoute(
                path: '/chat',
                builder: (context, state) =>
                    const ContentFrame(child: ChatScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: shellBranchKeys[2]!,
            routes: [
              GoRoute(
                path: '/calendar',
                builder: (context, state) => const ContentFrame(
                  maxWidth: WideLayout.twoPaneContent,
                  child: CalendarScreen(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: shellBranchKeys[3]!,
            routes: [
              GoRoute(
                path: '/feed',
                builder: (context, state) =>
                    const ContentFrame(child: MemoriesScreen()),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});

/// Listens to auth state changes and notifies GoRouter to re-evaluate redirects.
class _AuthChangeNotifier extends ChangeNotifier {
  late final ProviderSubscription<AuthState> _sub;

  _AuthChangeNotifier(Ref ref) {
    _sub = ref.listen(authProvider, (_, _) {
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _sub.close();
    super.dispose();
  }
}
