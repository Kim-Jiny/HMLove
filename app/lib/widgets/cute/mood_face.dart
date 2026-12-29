import 'package:flutter/material.dart';

/// 기분 키(`happy`, `love` …) → 직접 그린 얼굴. 색 면과 표정만 쓴다.
/// 이모지 대신 쓰며 어떤 기기에서도 같은 모양으로 나온다.
class MoodFace extends StatelessWidget {
  final String? moodKey;
  final double size;

  /// true 면 바뀔 때 부드럽게 전환한다.
  final bool pop;

  const MoodFace({
    super.key,
    required this.moodKey,
    this.size = 48,
    this.pop = false,
  });

  @override
  Widget build(BuildContext context) {
    final face = SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _MoodFacePainter(moodKey)),
    );
    if (!pop) return face;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      child: KeyedSubtree(key: ValueKey(moodKey), child: face),
    );
  }
}

const _colors = <String, Color>{
  'happy': Color(0xFFFFD666),
  'love': Color(0xFFFF9DB1),
  'excited': Color(0xFFFFB27A),
  'grateful': Color(0xFFA9DFC6),
  'peaceful': Color(0xFFA8D3F5),
  'proud': Color(0xFFD7C3F5),
  'missing': Color(0xFFC4C0F2),
  'bored': Color(0xFFD9D6DE),
  'sad': Color(0xFF9FC3EC),
  'angry': Color(0xFFFF9A8C),
  'tired': Color(0xFFD5D1DE),
  'stressed': Color(0xFFBFD8CF),
};

/// 48x48 좌표로 그린다. 시안(design/redesign)의 SVG 와 같은 모양.
class _MoodFacePainter extends CustomPainter {
  final String? mood;
  _MoodFacePainter(this.mood);

  static const _ink = Color(0xFF2A2630);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 48);
    canvas.drawCircle(
      const Offset(24, 24),
      24,
      Paint()..color = _colors[mood] ?? const Color(0xFFE4E2E8),
    );

    final line = Paint()
      ..color = _ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = _ink;

    void stroke(Path p) => canvas.drawPath(p, line);
    Path curve(double x1, double y1, double cx, double cy, double x2) => Path()
      ..moveTo(x1, y1)
      ..quadraticBezierTo(cx, cy, x2, y1);
    void segment(double x1, double y1, double x2, double y2) =>
        canvas.drawLine(Offset(x1, y1), Offset(x2, y2), line);
    void dotEyes() {
      canvas.drawCircle(const Offset(17, 21), 2.8, fill);
      canvas.drawCircle(const Offset(31, 21), 2.8, fill);
    }

    void arcEyes({bool up = true}) {
      stroke(curve(14, up ? 22 : 20, 17, up ? 17 : 25, 20));
      stroke(curve(28, up ? 22 : 20, 31, up ? 17 : 25, 34));
    }

    void flatEyes() {
      segment(14, 21, 20, 21);
      segment(28, 21, 34, 21);
    }

    void heart(double x) {
      final p = Path()
        ..moveTo(x, 25)
        ..cubicTo(x - 9, 19, x - 3, 13, x, 18)
        ..cubicTo(x + 3, 13, x + 9, 19, x, 25)
        ..close();
      canvas.drawPath(p, fill);
    }

    void openMouth(double half, double y, double depth) {
      final p = Path()
        ..moveTo(24 - half, y)
        ..quadraticBezierTo(24, y + depth, 24 + half, y)
        ..close();
      canvas.drawPath(p, fill);
      stroke(p);
    }

    switch (mood) {
      case 'happy':
        arcEyes();
        stroke(curve(16, 29, 24, 38, 32));
      case 'love':
        heart(17);
        heart(31);
        stroke(curve(18, 31, 24, 36, 30));
      case 'excited':
        dotEyes();
        openMouth(8, 28, 13);
      case 'grateful':
        arcEyes(up: false);
        stroke(curve(17, 30, 24, 37, 31));
      case 'peaceful':
        flatEyes();
        stroke(curve(19, 31, 24, 34, 29));
      case 'proud':
        arcEyes();
        stroke(
          Path()
            ..moveTo(19, 32)
            ..quadraticBezierTo(27, 35, 31, 28),
        );
      case 'missing':
        dotEyes();
        stroke(curve(20, 32, 24, 29, 28));
      case 'bored':
        flatEyes();
        segment(20, 32, 28, 32);
      case 'sad':
        dotEyes();
        stroke(curve(17, 34, 24, 27, 31));
      case 'angry':
        segment(13, 15, 21, 18);
        segment(35, 15, 27, 18);
        dotEyes();
        stroke(curve(18, 33, 24, 28, 30));
      case 'tired':
        flatEyes();
        canvas.drawCircle(const Offset(24, 32), 3.4, fill);
      case 'stressed':
        stroke(
          Path()
            ..moveTo(14, 18)
            ..lineTo(20, 21)
            ..lineTo(14, 24),
        );
        stroke(
          Path()
            ..moveTo(34, 18)
            ..lineTo(28, 21)
            ..lineTo(34, 24),
        );
        stroke(
          Path()
            ..moveTo(18, 32)
            ..quadraticBezierTo(21, 29, 24, 32)
            ..quadraticBezierTo(27, 35, 30, 32),
        );
      default:
        dotEyes();
        stroke(curve(20, 31, 24, 34, 28));
    }
  }

  @override
  bool shouldRepaint(_MoodFacePainter old) => old.mood != mood;
}
