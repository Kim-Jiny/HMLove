import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hive/hive.dart';
import 'package:hmlove/core/api_client.dart';
import 'package:hmlove/core/constants.dart';
import 'package:hmlove/core/app_back.dart';
import 'package:hmlove/core/theme.dart';
import 'package:hmlove/widgets/common/skeleton.dart';
import 'package:hmlove/widgets/cute/motion.dart';
import 'package:hmlove/providers/compose_provider.dart';
import 'package:hmlove/screens/auth/login_screen.dart';
import 'package:hmlove/widgets/common/pair_mark.dart';
import 'package:hmlove/screens/add_sheet.dart';
import 'package:hmlove/screens/memories/memories_screen.dart';
import 'package:hmlove/widgets/cute/mood_face.dart';
import 'package:hmlove/screens/more/appearance_screen.dart';
import 'package:hmlove/providers/auth_provider.dart';
import 'package:hmlove/screens/calendar/calendar_screen.dart';
import 'package:hmlove/screens/cute_nav_bar.dart';
import 'package:hmlove/screens/diary/diary_write_screen.dart';
import 'package:hmlove/screens/fight/fight_write_screen.dart';
import 'package:hmlove/screens/home/home_screen.dart';
import 'package:hmlove/screens/letter/letter_write_screen.dart';
import 'package:hmlove/screens/more/account_screen.dart';
import 'package:hmlove/screens/more/more_screen.dart';
import 'package:hmlove/models/diary_entry.dart';
import 'package:hmlove/models/user.dart';
import 'package:intl/date_symbol_data_local.dart';

/// 조회는 빈 값(홈 요약만 커플 정보), 저장은 항상 실패하는 가짜 서버.
class _FakeServer implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final isWrite = options.method != 'GET';
    final body = isWrite
        ? {'error': '서버에 저장하지 못했어요'}
        : options.path == '/home/summary'
        ? {
            'couple': {
              'id': 'c1',
              'inviteCode': 'ABC123',
              'startDate': '2024-03-14T00:00:00.000',
              'users': [_user('me', '지니'), _user('you', '하루')],
              'createdAt': '2024-03-14T00:00:00.000',
              'updatedAt': '2024-03-14T00:00:00.000',
            },
            'question': {
              'id': 'q1',
              'questionText': '상대가 개그맨이 된다면?',
              'date': '2026-12-29',
              'partnerAnswer': {'answered': true},
              'bothAnswered': false,
              'canReveal': false,
            },
            'missions': {
              'daily': {
                'id': 'm1',
                'type': 'DAILY',
                'title': '서로 칭찬 한 가지 하기',
                'description': '',
                'date': '2026-12-29',
              },
            },
          }
        : _sample[options.path] ?? <String, dynamic>{};
    return ResponseBody.fromString(
      jsonEncode(body),
      isWrite ? 500 : 200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Map<String, dynamic> _user(String id, String name) => {
  'id': id,
  'email': '$id@example.com',
  'nickname': name,
  'coupleId': 'c1',
  'isCoupleComplete': true,
  'createdAt': '2024-03-14T00:00:00.000',
  'updatedAt': '2024-03-14T00:00:00.000',
};

final _sample = <String, Map<String, dynamic>>{
  '/diary': {
    'entries': [
      {
        'id': 'd1',
        'authorId': 'me',
        'author': {'nickname': '지니'},
        'kind': 'SHARED',
        'entryDate': '2026-12-28T12:00:00.000',
        'mood': 'peaceful',
        'content': '오늘은 아무 일도 없었는데도 네 얼굴을 보니까 다 괜찮아졌어.',
      },
    ],
  },
  '/letter': {
    'letters': [
      {
        'id': 'l1',
        'title': '올해도 고마웠어',
        'deliveryDate': '2026-12-27T09:00:00.000',
        'status': 'DELIVERED',
        'writerId': 'you',
        'writerNickname': '하루',
        'receiverId': 'me',
        'coupleId': 'c1',
        'createdAt': '2026-12-20T00:00:00.000',
        'updatedAt': '2026-12-20T00:00:00.000',
      },
    ],
  },
};

final _shot = GlobalKey();

Widget _app(Widget screen, {double textScale = 1}) {
  final router = GoRouter(
    initialLocation: '/start/screen',
    routes: [
      GoRoute(
        path: '/start',
        builder: (_, _) => const Scaffold(body: Text('이전 화면')),
        routes: [GoRoute(path: 'screen', builder: (_, _) => screen)],
      ),
    ],
  );
  return ProviderScope(
    overrides: [
      dioProvider.overrideWithValue(
        Dio(BaseOptions(baseUrl: 'http://test'))
          ..httpClientAdapter = _FakeServer(),
      ),
      currentUserProvider.overrideWithValue(User.fromJson(_user('me', '지니'))),
    ],
    child: RepaintBoundary(
      key: _shot,
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.theme,
        routerConfig: router,
        locale: const Locale('ko', 'KR'),
        supportedLocales: const [Locale('ko', 'KR')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
      ),
    ),
  );
}

/// 반복 애니메이션이 있어 pumpAndSettle 대신 정해진 만큼만 진행한다.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    // 가짜 서버 응답과 Hive 쓰기는 실제 비동기라 잠깐 흘려 준다.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 250));
  }
}

void _phone(WidgetTester tester, {Size size = const Size(393, 852)}) {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

/// SHOT_DIR 이 있을 때만 화면을 PNG 로 남긴다(눈으로 확인용).
Future<void> _capture(WidgetTester tester, String name) async {
  final dir = Platform.environment['SHOT_DIR'];
  if (dir == null) return;
  await tester.runAsync(() async {
    final boundary =
        _shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$dir/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> _loadFont(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final path in paths) {
    loader.addFont(
      File(path).readAsBytes().then((b) => ByteData.sublistView(b)),
    );
  }
  await loader.load();
}

class _AddHost extends ConsumerWidget {
  const _AddHost();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    bottomNavigationBar: CuteNavBar(
      selectedBranch: 0,
      onSelect: (_) {},
      onAdd: () => showAddSheet(context, ref, goBranch: (_) {}),
      entries: const [
        NavEntry(
          branch: 0,
          label: '오늘',
          icon: Icons.home_outlined,
          activeIcon: Icons.home,
        ),
      ],
    ),
  );
}

class _Faces extends StatelessWidget {
  const _Faces();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final k in [
            'happy',
            'love',
            'excited',
            'grateful',
            'peaceful',
            'proud',
            'missing',
            'bored',
            'sad',
            'angry',
            'tired',
            'stressed',
          ])
            MoodFace(moodKey: k, size: 72),
        ],
      ),
    ),
  );
}

void main() {
  late Directory hiveDir;

  setUpAll(() async {
    // 테스트에는 네이티브 플러그인이 없으므로 호출만 받아 준다.
    final messenger =
        TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
    for (final channel in [
      'plugins.flutter.io/google_mobile_ads',
      'home_widget',
    ]) {
      messenger.setMockMessageHandler(
        channel,
        (_) async => const StandardMethodCodec().encodeSuccessEnvelope(null),
      );
    }
    await initializeDateFormatting('ko');
    hiveDir = Directory.systemTemp.createTempSync('hmlove_test');
    Hive.init(hiveDir.path);
    await Hive.openBox(AppConstants.authBox);
    final settings = await Hive.openBox(AppConstants.settingsBox);
    await Hive.openBox(AppConstants.cacheBox);
    await settings.put(AppConstants.adsRemovedKey, true);

    await _loadFont('Pretendard', [
      for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold'])
        'assets/fonts/Pretendard-$w.otf',
    ]);
    final flutterRoot = Platform.environment['FLUTTER_ROOT'];
    if (flutterRoot != null) {
      await _loadFont('MaterialIcons', [
        '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      ]);
    }
  });

  // Hive.close 는 가짜 시계 안에서 시작된 쓰기를 기다리다 멈출 수 있어 폴더만 지운다.
  tearDownAll(() => hiveDir.deleteSync(recursive: true));

  group('작성 중 이탈 확인', () {
    testWidgets('내용이 없으면 바로 나간다', (tester) async {
      _phone(tester);
      await tester.pumpWidget(
        _app(const DiaryWriteScreen(kind: DiaryKind.shared)),
      );
      await _settle(tester);

      await tester.tap(find.byType(BackButton));
      await _settle(tester);

      expect(find.text('이전 화면'), findsOneWidget);
    });

    testWidgets('쓰던 내용이 있으면 물어보고, 계속 쓰기를 누르면 남는다', (tester) async {
      _phone(tester);
      await tester.pumpWidget(
        _app(const DiaryWriteScreen(kind: DiaryKind.shared)),
      );
      await _settle(tester);
      await tester.enterText(find.byType(TextField), '오늘의 일기');
      await tester.pump();

      await tester.tap(find.byType(BackButton));
      await _settle(tester);
      expect(find.text('작성을 그만둘까요?'), findsOneWidget);
      await _capture(tester, 'discard_dialog');

      await tester.tap(find.text('계속 쓰기'));
      await _settle(tester);
      expect(find.text('오늘의 일기'), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await _settle(tester);
      await tester.tap(find.text('나가기'));
      await _settle(tester);
      expect(find.text('이전 화면'), findsOneWidget);
    });
  });

  group('저장에 실패하면 쓴 내용이 남는다', () {
    testWidgets('편지 임시저장', (tester) async {
      _phone(tester);
      await tester.pumpWidget(_app(const LetterWriteScreen()));
      await _settle(tester);
      await tester.enterText(find.byType(TextFormField).first, '제목');
      await tester.enterText(find.byType(TextFormField).last, '본문');
      await tester.ensureVisible(find.text('임시저장'));
      await tester.tap(find.text('임시저장'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('서버에 저장하지 못했어요'), findsOneWidget);
      expect(find.text('임시저장되었습니다'), findsNothing);
      expect(find.text('본문'), findsOneWidget);
      await _settle(tester);
    });

    testWidgets('다툼 기록', (tester) async {
      _phone(tester);
      await tester.pumpWidget(_app(const FightWriteScreen()));
      await _settle(tester);
      await tester.enterText(find.byType(TextFormField).first, '연락 문제');
      await tester.tap(find.text('저장'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('서버에 저장하지 못했어요'), findsOneWidget);
      expect(find.text('연락 문제'), findsOneWidget);
      await _settle(tester);
    });
  });

  group('화면 구성', () {
    testWidgets('오늘: 함께한 날과 콕 보내기, 기다리는 것', (tester) async {
      _phone(tester);
      await tester.pumpWidget(_app(const HomeScreen()));
      await _settle(tester);

      expect(find.text('보고 싶어 보내기'), findsOneWidget);
      expect(find.text('나를 기다리는 것'), findsOneWidget);
      expect(find.text('답하기'), findsOneWidget);
      expect(find.text('완료'), findsOneWidget);
      await _capture(tester, 'home');
    });

    testWidgets('우리: 가끔 쓰는 것과 계정 관리', (tester) async {
      _phone(tester, size: const Size(393, 1100));
      await tester.pumpWidget(_app(const MoreScreen()));
      await _settle(tester);

      for (final title in ['가끔 쓰는 것', '다툼 기록', '화면과 색', '계정 관리']) {
        expect(find.text(title), findsOneWidget);
      }
      expect(find.text('회원탈퇴'), findsNothing);
      await _capture(tester, 'more');
    });

    testWidgets('추억: 네 가지 탭', (tester) async {
      _phone(tester);
      await tester.pumpWidget(_app(const MemoriesScreen()));
      await _settle(tester);

      for (final title in ['전체', '사진', '일기', '편지']) {
        expect(find.text(title), findsOneWidget);
      }
      await _capture(tester, 'memories');
    });

    testWidgets('추억을 보는 중에 사진 올리기를 고르면 작성창이 열린다', (tester) async {
      _phone(tester);
      await tester.pumpWidget(_app(const MemoriesScreen()));
      await _settle(tester);

      ProviderScope.containerOf(
        tester.element(find.byType(MemoriesScreen)),
      ).read(composeProvider.notifier).request(ComposeRequest.post);
      await _settle(tester);

      expect(tester.takeException(), isNull);
      expect(find.byType(BottomSheet), findsOneWidget);
      await _capture(tester, 'compose_post');
    });

    testWidgets('버튼은 눌리면 작아졌다가 튕겨 돌아온다', (tester) async {
      _phone(tester);
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: Center(
              child: PressScale(
                child: FilledButton(onPressed: () {}, child: const Text('확인')),
              ),
            ),
          ),
        ),
      );
      await _settle(tester);
      double scale() => tester
          .widget<Transform>(
            find
                .ancestor(
                  of: find.byType(FilledButton),
                  matching: find.byType(Transform),
                )
                .first,
          )
          .transform
          .entry(0, 0);

      final press = await tester.startGesture(
        tester.getCenter(find.byType(FilledButton)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(scale(), lessThan(0.96));

      await press.up();
      await tester.pump();
      var peak = 0.0;
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        if (scale() > peak) peak = scale();
      }
      expect(peak, greaterThan(1.0), reason: '제 크기를 살짝 넘겼다 돌아온다');
      await tester.pump(const Duration(seconds: 1));
      expect(scale(), moreOrLessEquals(1, epsilon: 0.001));
    });

    testWidgets('스켈레톤은 좁은 화면에서도 넘치지 않는다', (tester) async {
      _phone(tester);
      final all = {
        'today': Skeleton.today(),
        'feed': Skeleton.feed(),
        'list': Skeleton.list(),
        'cards': Skeleton.cards(),
        'grid': Skeleton.grid(),
        'article': Skeleton.article(),
        'chat': Skeleton.chat(),
      };
      for (final e in all.entries) {
        await tester.pumpWidget(_app(Scaffold(body: e.value)));
        await tester.pump(const Duration(milliseconds: 500));
        expect(tester.takeException(), isNull, reason: e.key);
        await _capture(tester, 'skeleton_${e.key}');
      }
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets(
      '뒤로 가기: 앱을 끄지 않는다',
      (tester) async {
        final calls = <String>[];
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('hmlove/app'),
          (call) async {
            calls.add(call.method);
            return null;
          },
        );
        final router = GoRouter(
          initialLocation: '/letter', // 알림으로 바로 들어온 상황
          routes: [
            GoRoute(path: '/home', builder: (_, _) => const Text('오늘 화면')),
            GoRoute(path: '/letter', builder: (_, _) => const Text('편지 화면')),
          ],
        );
        addTearDown(router.dispose);
        await tester.pumpWidget(
          MaterialApp.router(
            routeInformationProvider: router.routeInformationProvider,
            routeInformationParser: router.routeInformationParser,
            routerDelegate: router.routerDelegate,
            backButtonDispatcher: KeepAliveBackButtonDispatcher(router),
          ),
        );
        await tester.pumpAndSettle();

        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('오늘 화면'), findsOneWidget);
        expect(calls, isEmpty);

        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(calls, ['moveToBack']);
        expect(find.text('오늘 화면'), findsOneWidget);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );

    testWidgets('더하기 시트: 작성 항목이 모여 있다', (tester) async {
      _phone(tester);
      await tester.pumpWidget(_app(const _AddHost()));
      await _settle(tester);
      await tester.tap(find.byIcon(Icons.add));
      await _settle(tester);

      for (final title in ['사진이나 글', '교환일기', '편지', '일정']) {
        expect(find.text(title), findsOneWidget);
      }
      await _capture(tester, 'add_sheet');
    });

    testWidgets('계정 관리에 해제·탈퇴가 있다', (tester) async {
      _phone(tester);
      await tester.pumpWidget(_app(const AccountScreen()));
      await _settle(tester);

      expect(find.text('커플 해제'), findsOneWidget);
      expect(find.text('회원탈퇴'), findsOneWidget);
      await _capture(tester, 'account');
    });

    testWidgets('캘린더 형식 버튼은 한글이다', (tester) async {
      _phone(tester);
      await tester.pumpWidget(_app(const CalendarScreen()));
      await _settle(tester);

      expect(find.text('월'), findsNWidgets(2)); // 요일 '월' + 형식 버튼
      expect(find.text('위시'), findsOneWidget);
      expect(find.text('2 weeks'), findsNothing);
      await _capture(tester, 'calendar');
    });
  });

  group('색 설정', () {
    tearDown(() {
      AppTheme.isDark = false;
      AppTheme.palette = AppPalette.all.first;
    });

    testWidgets('고른 색과 모드를 저장한다', (tester) async {
      _phone(tester);
      await tester.pumpWidget(_app(const AppearanceScreen()));
      await _settle(tester);
      await tester.tap(find.text('보라와 초록'));
      await tester.tap(find.text('어둡게'));
      await _settle(tester);

      final box = Hive.box(AppConstants.settingsBox);
      expect(box.get('palette'), 'violet_green');
      expect(box.get('themeMode'), 'dark');
      await _capture(tester, 'appearance');
    });

    for (final (name, screen) in <(String, Widget)>[
      ('home', const HomeScreen()),
      ('more', const MoreScreen()),
      ('memories', const MemoriesScreen()),
      ('calendar', const CalendarScreen()),
      ('letter', const LetterWriteScreen()),
      ('faces', const _Faces()),
      ('login', const LoginScreen()),
      ('splashmark', const Scaffold(body: Center(child: PairMark(size: 96)))),
    ]) {
      testWidgets('다크 $name', (tester) async {
        AppTheme.isDark = true;
        _phone(tester);
        await tester.pumpWidget(_app(screen));
        await _settle(tester);
        await _capture(tester, 'dark_$name');
      });
    }
  });

  // 작은 폰 + 가장 큰 글씨에서 넘침(overflow)이 나면 테스트가 실패한다.
  group('작은 화면 · 큰 글씨', () {
    for (final (name, screen) in <(String, Widget)>[
      ('홈', const HomeScreen()),
      ('더보기', const MoreScreen()),
      ('계정 관리', const AccountScreen()),
      ('캘린더', const CalendarScreen()),
      ('편지 쓰기', const LetterWriteScreen()),
      ('추억', const MemoriesScreen()),
    ]) {
      testWidgets(name, (tester) async {
        _phone(tester, size: const Size(360, 740));
        await tester.pumpWidget(_app(screen, textScale: 1.3));
        await _settle(tester);
        await _capture(tester, 'large_$name');
      });
    }

    testWidgets('하단 탭', (tester) async {
      _phone(tester, size: const Size(360, 740));
      await tester.pumpWidget(
        _app(
          Scaffold(
            bottomNavigationBar: CuteNavBar(
              selectedBranch: 0,
              onSelect: (_) {},
              onAdd: () {},
              entries: [
                for (final (i, label) in ['오늘', '대화', '추억', '일정'].indexed)
                  NavEntry(
                    branch: i,
                    label: label,
                    icon: Icons.home_outlined,
                    activeIcon: Icons.home,
                  ),
              ],
            ),
          ),
          textScale: 1.3,
        ),
      );
      await _settle(tester);
    });
  });
}
