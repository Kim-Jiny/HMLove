import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 더하기 버튼에서 고른 작성 요청. 해당 탭 화면이 받아서 연 뒤 비운다.
enum ComposeRequest { post, event }

class ComposeNotifier extends Notifier<ComposeRequest?> {
  @override
  ComposeRequest? build() => null;

  void request(ComposeRequest value) => state = value;
  void clear() => state = null;
}

final composeProvider = NotifierProvider<ComposeNotifier, ComposeRequest?>(
  ComposeNotifier.new,
);
