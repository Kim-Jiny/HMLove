import 'dart:async';
import 'dart:convert';
import 'dart:io' show HttpClient;
import 'dart:ui' show DartPluginRegistrant;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_naver_map/flutter_naver_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:home_widget/home_widget.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:timeago/timeago.dart' as timeago;

import 'core/app_back.dart';
import 'core/ad_service.dart';
import 'core/api_client.dart';
import 'core/constants.dart';
import 'core/notification_sound_service.dart';
import 'core/pending_route.dart';
import 'core/push_notification_service.dart';
import 'core/router.dart';
import 'core/social_auth_service.dart';
import 'core/store_mode.dart';
import 'core/theme.dart';
import 'core/widget_photo.dart';
import 'core/widget_service.dart';
import 'firebase_options.dart';
import 'providers/appearance_provider.dart';
import 'providers/auth_provider.dart';

String _defaultWidgetEventColor(String eventType, bool isAnniversary) {
  if (isAnniversary) return '#E91E63';
  switch (eventType) {
    case 'schedule':
      return '#1976D2';
    case 'device':
      return '#4CAF50';
    case 'feed':
      return '#FF9800';
    default:
      return '#E91E63';
  }
}

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // BG 핸들러는 별도 isolate 라 [Push BG] 태그로 logcat 에서 구분 가능 (debug only).
  if (kDebugMode) {
    debugPrint(
      '[Push BG] fired — type=${message.data['type']}, data=${message.data}',
    );
  }

  // 이 isolate 에 pubspec 의 모든 플러그인 등록. 안 하면 home_widget /
  // HomeWidget.getWidgetData 같은 호출이 채널 미등록으로 null 만 돌려준다.
  DartPluginRegistrant.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  if (message.data['type'] == 'calendar_sync') {
    // iOS: timeline reload → 위젯이 서버에서 직접 최신 데이터 조회
    await HomeWidget.updateWidget(iOSName: 'HMLoveWidget');

    // Android: SharedPreferences 데이터를 서버에서 갱신 후 위젯 업데이트
    try {
      await HomeWidget.setAppGroupId('group.com.jiny.hmlove');
      final token = await HomeWidget.getWidgetData<String>('authToken');
      final baseUrl = await HomeWidget.getWidgetData<String>('apiBaseUrl');
      if (token != null && baseUrl != null) {
        final now = DateTime.now();
        final currentYm = '${now.year}-${now.month.toString().padLeft(2, '0')}';
        // 위젯이 실제 표시 중인 월(prev/next 네비게이션 반영)도 같이 갱신
        final displayedYm = await HomeWidget.getWidgetData<String>(
          'calendarYearMonth',
        );
        final months = <String>{
          currentYm,
          if (displayedYm != null && displayedYm.isNotEmpty) displayedYm,
        };
        final client = HttpClient();
        try {
          for (final ym in months) {
            try {
              final request = await client.getUrl(
                Uri.parse('$baseUrl/calendar/$ym'),
              );
              request.headers.set('Authorization', 'Bearer $token');
              final response = await request.close();
              if (response.statusCode == 200) {
                final body = await response.transform(utf8.decoder).join();
                final data = jsonDecode(body) as Map<String, dynamic>;
                final events = data['events'] as List<dynamic>;
                final widgetEvents = events
                    .where((e) => e['_auto'] != true)
                    .map((e) {
                      final event = e as Map<String, dynamic>;
                      final isAnniversary = event['isAnniversary'] == true;
                      final eventType =
                          event['eventType'] as String? ?? 'schedule';
                      return {
                        'date': (event['date'] as String).substring(0, 10),
                        'title': event['title'],
                        'color':
                            event['color'] ??
                            _defaultWidgetEventColor(eventType, isAnniversary),
                        'isAnniversary': isAnniversary,
                        'eventType': eventType,
                        // 위젯이 나/상대 색을 고르는 데 쓴다.
                        'createdBy': event['createdBy'] ?? event['authorId'],
                      };
                    })
                    .toList();
                final encoded = jsonEncode(widgetEvents);
                await HomeWidget.saveWidgetData('calendarEvents_$ym', encoded);
                if (ym == currentYm) {
                  await HomeWidget.saveWidgetData('calendarEvents', encoded);
                }
              }
            } catch (_) {
              // 단일 월 실패는 무시하고 다음 월 진행
            }
          }
        } finally {
          client.close();
        }
      }
    } catch (_) {
      // 백그라운드 fetch 실패 시 무시 — 포그라운드 복귀 시 갱신됨
    }
    await HomeWidget.updateWidget(androidName: 'HMLoveCalendarWidgetProvider');
  }

  // 그림 위젯 — silent push (doodle_widget_refresh) 또는 alert push (doodle) 둘 다에서
  // 서버 latest 를 받아 prefs 갱신 + 위젯 broadcast. (iOS NSE 가 안 도는 경우에도 fallback.)
  final pushType = message.data['type'];
  if (pushType == 'doodle_widget_refresh' || pushType == 'doodle') {
    if (kDebugMode) debugPrint('[Push BG] doodle — refreshing widget…');
    await WidgetService.refreshDoodleFromServer();
    if (kDebugMode) debugPrint('[Push BG] doodle — widget refresh done');
  }
}

/// Run [task] with a hard timeout. On timeout or any error, log and return
/// normally so startup never hangs on a single misbehaving plugin.
Future<void> _guardedInit(
  String label,
  Future<void> Function() task, {
  Duration timeout = const Duration(seconds: 4),
}) async {
  try {
    await task().timeout(timeout);
  } catch (e) {
    debugPrint('[init] $label skipped: $e');
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 필수: Hive + 로케일은 스플래시/라우터가 바로 의존하므로 runApp 이전에 완료.
  // Hive는 타임아웃 없이 반드시 완료해야 함 (auth 체크에 필수).
  try {
    await Hive.initFlutter();
    await Hive.openBox(AppConstants.authBox);
    await Hive.openBox(AppConstants.settingsBox);
    await Hive.openBox(AppConstants.cacheBox);
  } catch (e) {
    debugPrint('[init] Hive failed: $e');
  }
  await _guardedInit(
    'dateFormatting',
    () => initializeDateFormatting('ko_KR', null),
  );
  timeago.setLocaleMessages('ko', timeago.KoMessages());

  // Firebase 는 background handler 등록 때문에 runApp 전에 필요하지만,
  // 일부 디바이스에서 막히는 경우가 보고되어 타임아웃으로 보호.
  await _guardedInit('Firebase', () async {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  });

  // 카카오 SDK 초기화 — 키가 비어있으면 SDK 호출 시점에 사용자 친화적 에러 처리.
  if (AppConstants.kakaoNativeAppKey.isNotEmpty) {
    await _guardedInit('Kakao', () async {
      SocialAuthService.initKakao(nativeAppKey: AppConstants.kakaoNativeAppKey);
    });
  }

  // _HMLoveAppState.initState 가 HomeWidget.initiallyLaunchedFromHomeWidget()
  // 을 호출하는데, 이건 setAppGroupId 가 먼저 끝나야 PlatformException(-7) 안 남.
  // setAppGroupId는 단순 문자열 저장이라 빠르고, 실패해도 _guardedInit가 흡수.
  await _guardedInit('home_widget', WidgetService.initialize);

  runApp(const ProviderScope(child: HMLoveApp()));

  // 스플래시 빠져나온 뒤 백그라운드로 나머지 초기화. 실패해도 앱은 진행.
  // 순서: FCM 억제 → 사운드 → AdMob → NaverMap
  // (home_widget 은 위에서 runApp 전에 처리됨)
  // (AdMob, NaverMap 은 폴드/특정 디바이스에서 블록 보고 있어 반드시 비차단으로)
  // ignore: unawaited_futures
  _initDeferred();
}

Future<void> _initDeferred() async {
  await _guardedInit(
    'FCM suppressForeground',
    PushNotificationService.suppressForegroundNotifications,
  );
  await _guardedInit('notificationSound', NotificationSoundService.initialize);
  await _guardedInit(
    'AdMob',
    AdService.initialize,
    timeout: const Duration(seconds: 8),
  );
  await _guardedInit(
    'NaverMap',
    () => FlutterNaverMap().init(
      clientId: AppConstants.naverMapClientId,
      onAuthFailed: (ex) =>
          debugPrint('[NaverMap] Auth failed: ${ex.code} - ${ex.message}'),
    ),
    timeout: const Duration(seconds: 8),
  );
}

class HMLoveApp extends ConsumerStatefulWidget {
  const HMLoveApp({super.key});

  @override
  ConsumerState<HMLoveApp> createState() => _HMLoveAppState();
}

class _HMLoveAppState extends ConsumerState<HMLoveApp>
    with WidgetsBindingObserver {
  KeepAliveBackButtonDispatcher? _backDispatcher;
  Appearance? _widgetAppearance;

  /// 색 설정이 바뀌면(처음 실행 포함) 위젯도 따라 바꾼다.
  void _syncWidgetAppearance(Appearance appearance) {
    final last = _widgetAppearance;
    if (last?.palette == appearance.palette && last?.mode == appearance.mode) {
      return;
    }
    // 첫 실행: 위젯 배경 사진(기본 이미지 포함)을 한 번 넣어 둔다.
    if (last == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        WidgetPhoto.push().catchError(
          (Object e) => debugPrint('[Widget] photo: $e'),
        );
      });
    }
    _widgetAppearance = appearance;
    WidgetService.updateAppearance(
      appearance.palette,
      appearance.mode,
    ).catchError((Object e) => debugPrint('[Widget] appearance: $e'));
  }

  StreamSubscription<Uri?>? _widgetClickSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    // 스토어 촬영 모드에서만 동작 (일반 빌드에서는 즉시 반환)
    startStoreRouteWatcher(ref.read(routerProvider));

    // Wire the API client's force-logout callback to the auth provider so
    // persistent server failures can kick the user back to /login.
    ApiClient.onForceLogout = (reason) async {
      await ref.read(authProvider.notifier).forceLogout(reason);
    };

    // 위젯 탭 — warm/foreground (widgetClicked) 와 cold (initiallyLaunched) 양쪽.
    // 인증 상태에 따라 즉시 go() 하거나 pending 으로 저장해 router redirect 가
    // splash → 정확한 경로로 이어가게 한다.
    _widgetClickSub = HomeWidget.widgetClicked.listen(_handleWidgetClick);
    HomeWidget.initiallyLaunchedFromHomeWidget().then((uri) {
      if (!mounted) return;
      _handleWidgetClick(uri);
    });
  }

  @override
  void dispose() {
    _widgetClickSub?.cancel();
    _widgetClickSub = null;
    ApiClient.onForceLogout = null;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _handleWidgetClick(Uri? uri) {
    if (uri == null) return;
    final route = _widgetUriToRoute(uri);
    if (route == null) return;
    final status = ref.read(authProvider).status;
    if (status == AuthStatus.authenticated) {
      ref.read(routerProvider).go(route);
    } else if (status == AuthStatus.initial) {
      // 인증 풀린 후 router redirect 의 splash → home 분기에서 consume 됨.
      setPendingWidgetRoute(route);
    }
  }

  String? _widgetUriToRoute(Uri uri) {
    // Widget URIs use the form hmlove://<section> (e.g. hmlove://calendar).
    final target = uri.host.isNotEmpty
        ? uri.host
        : (uri.pathSegments.isNotEmpty ? uri.pathSegments.first : '');
    switch (target) {
      case 'calendar':
        return '/calendar';
      case 'doodle':
        return '/doodle';
      case 'home':
        return '/home';
      case 'feed':
        return '/feed';
      case 'more':
        return '/home';
      case 'chat':
        return '/chat';
      case 'letter':
        return '/letter';
      case 'question':
        return '/question';
      case 'wishlist':
        return '/wishlist';
      case 'diary':
        return '/diary';
      case 'fortune':
        return '/fortune';
      case 'anniversary':
        return '/anniversary';
      case 'photo-map':
        return '/photo-map';
      default:
        return null;
    }
  }

  @override
  void didChangePlatformBrightness() => setState(() {});

  /// 색 토큰은 getter 라 위젯이 구독하지 못한다. 색이 바뀌면 화면 상태는 둔 채
  /// 전체를 한 번 다시 그린다.
  void _applyColors(Appearance appearance) {
    final dark = appearance.isDark(
      WidgetsBinding.instance.platformDispatcher.platformBrightness,
    );
    if (AppTheme.isDark == dark && AppTheme.palette == appearance.palette) {
      return;
    }
    AppTheme.isDark = dark;
    AppTheme.palette = appearance.palette;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      void rebuild(Element e) {
        e.markNeedsBuild();
        e.visitChildren(rebuild);
      }

      (context as Element).visitChildren(rebuild);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      // When the user returns to the app after a backend redeploy, re-verify
      // the session. checkAuthStatus() internally clears tokens on failure
      // which flips AuthStatus to unauthenticated → GoRouter sends them to
      // /login. Only re-verify if the user is currently logged in.
      final authState = ref.read(authProvider);
      if (authState.status == AuthStatus.authenticated) {
        ref.read(authProvider.notifier).checkAuthStatus();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    final appearance = ref.watch(appearanceProvider);
    _applyColors(appearance);
    _syncWidgetAppearance(appearance);

    return GestureDetector(
      onTap: () {
        FocusManager.instance.primaryFocus?.unfocus();
      },
      child: MaterialApp.router(
        title: AppConstants.appName,
        theme: AppTheme.theme,
        routeInformationProvider: router.routeInformationProvider,
        routeInformationParser: router.routeInformationParser,
        routerDelegate: router.routerDelegate,
        backButtonDispatcher: _backDispatcher ??= KeepAliveBackButtonDispatcher(
          router,
        ),
        debugShowCheckedModeBanner: false,
        locale: const Locale('ko', 'KR'),
        supportedLocales: const [Locale('ko', 'KR'), Locale('en', 'US')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        // 큰 글씨 설정은 따르되, 레이아웃이 깨지지 않는 범위로 제한한다.
        builder: (context, child) {
          final mediaQuery = MediaQuery.of(context);
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: AppTheme.overlayStyle,
            child: MediaQuery(
              data: mediaQuery.copyWith(
                textScaler: mediaQuery.textScaler.clamp(
                  minScaleFactor: 0.8,
                  maxScaleFactor: 1.3,
                ),
              ),
              child: child!,
            ),
          );
        },
      ),
    );
  }
}
