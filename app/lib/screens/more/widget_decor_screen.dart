import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/design_tokens.dart';
import '../../core/theme.dart';
import '../../core/widget_photo.dart';
import '../../widgets/cute/motion.dart';

/// 홈 화면 위젯의 배경 사진을 고른다.
class WidgetDecorScreen extends StatefulWidget {
  const WidgetDecorScreen({super.key});

  @override
  State<WidgetDecorScreen> createState() => _WidgetDecorScreenState();
}

class _WidgetDecorScreenState extends State<WidgetDecorScreen> {
  List<DefaultPhoto> _defaults = const [];
  String? _choice;
  ImageProvider? _custom;
  double _alignY = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final defaults = await WidgetPhoto.defaults();
    final choice = await WidgetPhoto.choice();
    final file = await WidgetPhoto.customFile();
    if (!mounted) return;
    setState(() {
      _defaults = defaults;
      _choice = choice;
      _custom = file.existsSync() ? FileImage(file) : null;
      _alignY = WidgetPhoto.alignY;
    });
  }

  Future<void> _apply(Future<void> Function() change) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await change();
    } catch (e) {
      debugPrint('[WidgetPhoto] $e');
      messenger.showSnackBar(
        const SnackBar(content: Text('위젯에 사진을 넣지 못했어요. 다시 골라 주세요.')),
      );
    }
    await _load();
  }

  Future<void> _pick() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 88,
    );
    if (picked == null) return;
    await _apply(() => WidgetPhoto.useFile(picked.path));
  }

  /// 선택한 배경의 (중간 위젯용, 작은 위젯용) 그림.
  (ImageProvider?, ImageProvider?) get _current {
    if (_choice == WidgetPhoto.custom) return (_custom, _custom);
    for (final p in _defaults) {
      if (p.id == _choice) return (AssetImage(p.medium), AssetImage(p.small));
    }
    return (null, null);
  }

  @override
  Widget build(BuildContext context) {
    final (medium, small) = _current;
    return Scaffold(
      appBar: AppBar(title: const Text('위젯 꾸미기')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.page),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                children: [
                  _Preview(image: medium, alignY: _alignY, aspect: 2.14),
                  const SizedBox(height: AppSpace.md),
                  Row(
                    children: [
                      const Spacer(),
                      Expanded(
                        flex: 2,
                        child: _Preview(
                          image: small,
                          alignY: _alignY,
                          aspect: 1,
                        ),
                      ),
                      const Spacer(),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (_choice == WidgetPhoto.custom) ...[
            const SizedBox(height: AppSpace.lg),
            Row(
              children: [
                Text(
                  '위아래 위치',
                  style: TextStyle(
                    fontSize: AppType.sub,
                    color: AppTheme.textSecondary,
                  ),
                ),
                Expanded(
                  child: Slider(
                    value: _alignY,
                    min: -1,
                    max: 1,
                    onChanged: (v) => setState(() => _alignY = v),
                    onChangeEnd: (v) =>
                        _apply(() => WidgetPhoto.select(_choice!, alignY: v)),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppSpace.lg),
          FilledButton.icon(
            onPressed: _pick,
            icon: const Icon(Icons.add_photo_alternate_outlined),
            label: const Text('앨범에서 사진 고르기'),
          ),
          const SizedBox(height: AppSpace.xxl),
          Text(
            '기본 이미지',
            style: TextStyle(
              fontSize: AppType.title,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpace.md),
          GridView.extent(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            maxCrossAxisExtent: 130,
            mainAxisSpacing: AppSpace.sm,
            crossAxisSpacing: AppSpace.sm,
            children: [
              if (_custom != null)
                _Thumb(
                  image: _custom!,
                  label: '내 사진',
                  selected: _choice == WidgetPhoto.custom,
                  onTap: () =>
                      _apply(() => WidgetPhoto.select(WidgetPhoto.custom)),
                ),
              for (var i = 0; i < _defaults.length; i++)
                _Thumb(
                  image: AssetImage(_defaults[i].small),
                  label: '기본 이미지 ${i + 1}',
                  selected: _choice == _defaults[i].id,
                  onTap: () =>
                      _apply(() => WidgetPhoto.select(_defaults[i].id)),
                ),
            ],
          ),
          const SizedBox(height: AppSpace.lg),
          Text(
            '사진은 이 휴대폰의 위젯에만 쓰이고 상대에게 보이지 않아요.',
            style: TextStyle(
              fontSize: AppType.caption,
              color: AppTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// 위젯과 같은 자르기·그늘·글자 자리를 보여주는 미리보기.
class _Preview extends StatelessWidget {
  final ImageProvider? image;
  final double alignY;
  final double aspect;
  const _Preview({
    required this.image,
    required this.alignY,
    required this.aspect,
  });

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: aspect,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(AppTheme.radiusLg),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: AppTheme.cardColor),
          if (image != null)
            Image(
              image: image!,
              fit: BoxFit.cover,
              alignment: Alignment(0, alignY),
              gaplessPlayback: true,
            ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0, 0.3, 1],
                colors: [
                  Color(0x4D000000),
                  Color(0x00000000),
                  Color(0xA6000000),
                ],
              ),
            ),
          ),
          const Positioned(
            left: AppSpace.md,
            bottom: AppSpace.sm,
            child: Text(
              '304일',
              style: TextStyle(
                fontSize: AppType.display,
                fontWeight: FontWeight.w700,
                color: Color(0xFFFFFFFF),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _Thumb extends StatelessWidget {
  final ImageProvider image;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _Thumb({
    required this.image,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: label,
    child: PressScale(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTheme.radiusMd + 3),
            border: Border.all(
              width: 3,
              color: selected ? AppTheme.primaryColor : AppTheme.cardColor,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppTheme.radiusMd - 3),
            child: Image(image: image, fit: BoxFit.cover),
          ),
        ),
      ),
    ),
  );
}
