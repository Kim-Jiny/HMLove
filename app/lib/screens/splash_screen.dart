import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api_client.dart';
import '../core/store_mode.dart';
import '../core/theme.dart';
import '../widgets/common/pair_mark.dart';
import '../providers/auth_provider.dart';
import '../core/design_tokens.dart';
import '../widgets/common/skeleton.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _checkAuth();
  }

  Future<void> _checkAuth() async {
    // 애니메이션이 한 번 보일 만큼만 기다린 뒤 인증을 확인한다.
    await Future<void>.delayed(const Duration(milliseconds: 1200));

    if (!mounted) return;

    // 스토어 촬영 모드: 토큰이 없으면 데모 계정으로 자동 로그인 (일반 빌드에선 비활성)
    if (storeModeEnabled && ApiClient.getAccessToken() == null) {
      final c = storeCredentials;
      await ref
          .read(authProvider.notifier)
          .login(email: c.email, password: c.password);
      if (!mounted) return;
    }

    try {
      // This will update authProvider state, which triggers
      // GoRouter's refreshListenable → redirect handles navigation
      await ref
          .read(authProvider.notifier)
          .checkAuthStatus()
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      // Safety net: if checkAuthStatus throws or times out,
      // force unauthenticated so the splash never gets stuck.
      if (!mounted) return;
      ref.read(authProvider.notifier).forceUnauthenticated();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // 네이티브 스플래시(colors.xml / LaunchScreen)와 같은 바탕색.
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const PairMark(size: 88),
            const SizedBox(height: AppSpace.xxl),
            Text(
              '우리연애',
              style: TextStyle(
                fontSize: AppType.display,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: AppSpace.xxxl),
            const Shimmer(child: SkeletonBox(width: 96, height: AppSpace.xs)),
          ],
        ),
      ),
    );
  }
}
