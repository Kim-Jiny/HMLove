import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

/// 앱을 끄지 않고 백그라운드로 보낸다. (안드로이드 전용)
Future<void> moveAppToBackground() async {
  if (defaultTargetPlatform != TargetPlatform.android) return;
  try {
    await const MethodChannel('hmlove/app').invokeMethod<void>('moveToBack');
  } on MissingPluginException {
    // 네이티브 쪽이 없는 환경에서는 아무것도 하지 않는다. 앱은 끄지 않는다.
  }
}

/// 뒤로 가기로 앱이 꺼지지 않게 한다.
///
/// 닫을 화면이 있으면 평소처럼 닫는다. 알림·위젯으로 바로 들어와 뒤에 쌓인
/// 화면이 없으면 '오늘' 로 가고, 로그인처럼 갈 곳이 없는 화면에서는
/// 백그라운드로 보낸다.
class KeepAliveBackButtonDispatcher extends RootBackButtonDispatcher {
  final GoRouter router;
  KeepAliveBackButtonDispatcher(this.router);

  static const _entryPaths = {
    '/splash',
    '/login',
    '/register',
    '/social-signup',
    '/couple-connect',
    '/home',
  };

  @override
  Future<bool> didPopRoute() async {
    if (await super.didPopRoute()) return true;
    final path = router.routerDelegate.currentConfiguration.uri.path;
    if (_entryPaths.contains(path)) {
      await moveAppToBackground();
    } else {
      router.go('/home');
    }
    return true;
  }
}
