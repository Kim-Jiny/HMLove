import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:home_widget/home_widget.dart';
import 'package:path_provider/path_provider.dart';

import 'constants.dart';
import 'widget_service.dart';

/// 위젯 배경 사진. 고른 사진이나 기본 이미지를 위젯이 읽을 수 있는 곳에 그려 넣는다.
/// 이 기기에만 저장한다.
class WidgetPhoto {
  WidgetPhoto._();

  /// 기본 이미지 폴더. `이름_small.jpg`(정사각형, 작은 위젯)와
  /// `이름_medium.jpg`(가로형, 중간 위젯) 한 쌍을 넣으면 목록에 자동으로 뜬다.
  /// `이름.jpg` 한 장만 넣으면 두 크기에 같이 쓴다.
  static const assetFolder = 'assets/widget_bg/';

  /// 직접 고른 사진을 뜻하는 선택값. 그 밖의 값은 기본 이미지 이름.
  static const custom = 'custom';

  static const _choiceKey = 'widgetPhotoChoice';
  static const _alignKey = 'widgetPhotoAlignY';
  static const _fileName = 'widget_photo_custom';
  static const _maxSide = 1000;

  static Box? get _box => Hive.isBoxOpen(AppConstants.settingsBox)
      ? Hive.box(AppConstants.settingsBox)
      : null;

  /// 세로 위치. -1(위) ~ 1(아래).
  static double get alignY => (_box?.get(_alignKey) as double?) ?? 0;

  /// 이름순 기본 이미지 목록.
  static Future<List<DefaultPhoto>> defaults() async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final file = RegExp(
      r'^(.+?)(_small|_medium)?\.(jpe?g|png|webp)$',
      caseSensitive: false,
    );
    final found = <String, Map<String, String>>{};
    for (final path in manifest.listAssets()) {
      if (!path.startsWith(assetFolder)) continue;
      final m = file.firstMatch(path.substring(assetFolder.length));
      if (m == null) continue;
      (found[m[1]!] ??= {})[m[2] ?? ''] = path;
    }
    return [
      for (final id in found.keys.toList()..sort())
        DefaultPhoto(
          id,
          small:
              found[id]!['_small'] ?? found[id]![''] ?? found[id]!['_medium']!,
          medium:
              found[id]!['_medium'] ?? found[id]![''] ?? found[id]!['_small']!,
        ),
    ];
  }

  static Future<File> customFile() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/$_fileName');
  }

  /// 지금 선택. 고른 사진이 없어졌거나 에셋이 바뀌었으면 첫 기본 이미지.
  static Future<String?> choice() async {
    final saved = _box?.get(_choiceKey) as String?;
    if (saved == custom && (await customFile()).existsSync()) return custom;
    final all = await defaults();
    if (all.any((p) => p.id == saved)) return saved;
    return all.isEmpty ? null : all.first.id;
  }

  static Future<void> select(String value, {double? alignY}) async {
    await _box?.put(_choiceKey, value);
    if (alignY != null) await _box?.put(_alignKey, alignY);
    await push();
  }

  /// 앨범에서 고른 파일을 보관하고 배경으로 쓴다.
  static Future<void> useFile(String path) async {
    final target = await customFile();
    await File(path).copy(target.path);
    await FileImage(target).evict();
    await select(custom, alignY: 0);
  }

  /// 현재 선택을 위젯에 반영한다.
  static Future<void> push() async {
    final value = await choice();
    if (value == null) return;
    await HomeWidget.saveWidgetData('widgetPhotoAlignY', alignY);
    if (value == custom) {
      final bytes = await (await customFile()).readAsBytes();
      await _render(bytes, 'widgetPhoto');
      await _render(bytes, 'widgetPhotoSmall');
    } else {
      final photo = (await defaults()).firstWhere((p) => p.id == value);
      Future<Uint8List> load(String asset) async =>
          (await rootBundle.load(asset)).buffer.asUint8List();
      await _render(await load(photo.medium), 'widgetPhoto');
      await _render(await load(photo.small), 'widgetPhotoSmall');
    }
    await WidgetService.refresh();
  }

  static Future<void> _render(Uint8List bytes, String key) async {
    final image = await _decode(bytes);
    final size = Size(image.width.toDouble(), image.height.toDouble());
    await HomeWidget.renderFlutterWidget(
      SizedBox.fromSize(
        size: size,
        child: RawImage(image: image, fit: BoxFit.cover),
      ),
      key: key,
      logicalSize: size,
      pixelRatio: 1,
    );
    image.dispose();
  }

  /// 로그아웃하면 고른 사진을 지운다.
  static Future<void> reset() async {
    await _box?.delete(_choiceKey);
    await _box?.delete(_alignKey);
    final file = await customFile();
    if (file.existsSync()) await file.delete();
    await HomeWidget.saveWidgetData<String?>('widgetPhoto', null);
    await HomeWidget.saveWidgetData<String?>('widgetPhotoSmall', null);
  }

  /// 긴 변을 [_maxSide] 이하로 줄여 읽는다(위젯은 메모리가 작다).
  static Future<ui.Image> _decode(Uint8List bytes) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final codec = await ui.instantiateImageCodecWithSize(
      buffer,
      getTargetSize: (w, h) {
        if (w <= _maxSide && h <= _maxSide) return const ui.TargetImageSize();
        return w >= h
            ? const ui.TargetImageSize(width: _maxSide)
            : const ui.TargetImageSize(height: _maxSide);
      },
    );
    final frame = await codec.getNextFrame();
    codec.dispose();
    return frame.image;
  }
}

/// 앱에 들어 있는 기본 이미지 한 벌.
class DefaultPhoto {
  final String id;
  final String small;
  final String medium;
  const DefaultPhoto(this.id, {required this.small, required this.medium});
}
