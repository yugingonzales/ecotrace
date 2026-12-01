import 'package:flutter/material.dart';

import '../../models/map_tree.dart';

class TreeMarker extends StatelessWidget {
  const TreeMarker({
    super.key,
    required this.code,
    required this.status,
    required this.color,
    required this.glyphColor,
    this.selected = false,
    this.onTap,
  });

  final String code;
  final TreeStatus status;
  final Color color;
  final Color glyphColor;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    // These dimensions match the admin portal's 25x34 SVG marker (30x39 when
    // active). The tree code remains available to accessibility and popups, but
    // is not rendered as a Flutter-only label below the map pin.
    final markerSize = selected ? 30.0 : 25.0;
    final markerHeight = markerSize + 9;
    final glyphSize = markerSize * 0.62;

    return RepaintBoundary(
      child: GestureDetector(
        onTap: onTap,
        child: Semantics(
          button: true,
          label: 'Tree marker $code',
          child: SizedBox(
            width: markerSize,
            height: markerHeight,
            child: Stack(
              alignment: Alignment.topCenter,
              clipBehavior: Clip.none,
              children: [
                CustomPaint(
                  size: Size(markerSize, markerHeight),
                  painter: _AdminTreeMarkerPainter(
                    markerColor: color,
                    glyphColor: glyphColor,
                    glyphSize: glyphSize,
                  ),
                ),
                if (status == TreeStatus.incident)
                  Positioned(
                    top: -3,
                    right: -4,
                    child: Container(
                      width: 13,
                      height: 13,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1),
                      ),
                      child: const Text(
                        '!',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          height: 1,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Draws the admin portal marker directly from its SVG `40x49` viewBox.
class _AdminTreeMarkerPainter extends CustomPainter {
  const _AdminTreeMarkerPainter({
    required this.markerColor,
    required this.glyphColor,
    required this.glyphSize,
  });

  final Color markerColor;
  final Color glyphColor;
  final double glyphSize;

  @override
  void paint(Canvas canvas, Size size) {
    final scaleX = size.width / 40;
    final scaleY = size.height / 49;
    canvas.save();
    canvas.scale(scaleX, scaleY);

    final markerPath = Path()
      ..moveTo(11, 27)
      ..lineTo(20, 40)
      ..lineTo(29, 27)
      ..close()
      ..addOval(Rect.fromCircle(center: const Offset(20, 18), radius: 15.5));
    canvas.drawShadow(markerPath, const Color(0x59000000), 3, false);

    final tailPaint = Paint()
      ..color = markerColor
      ..style = PaintingStyle.fill;
    final tail = Path()
      ..moveTo(11, 27)
      ..lineTo(20, 40)
      ..lineTo(29, 27)
      ..close();
    canvas.drawPath(tail, tailPaint);

    final circlePaint = Paint()
      ..color = markerColor
      ..style = PaintingStyle.fill;
    canvas.drawCircle(const Offset(20, 18), 15.5, circlePaint);

    final outlinePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawCircle(const Offset(20, 18), 15.5, outlinePaint);

    canvas.save();
    canvas.translate(20 - glyphSize / 2, 18 - glyphSize / 2);
    canvas.scale(glyphSize / 40, glyphSize / 40);
    final glyphPaint = Paint()
      ..color = glyphColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final glyph = Path()
      ..moveTo(20, 27)
      ..lineTo(20, 11)
      ..moveTo(20, 17)
      ..cubicTo(14.5, 16, 12.5, 12.5, 12.5, 9.5)
      ..cubicTo(16, 9.5, 20, 12, 20, 17)
      ..moveTo(20, 21)
      ..cubicTo(25.5, 20, 27.5, 16.5, 27.5, 13.5)
      ..cubicTo(24, 13.5, 20, 16, 20, 21);
    canvas.drawPath(glyph, glyphPaint);
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _AdminTreeMarkerPainter oldDelegate) =>
      oldDelegate.markerColor != markerColor ||
      oldDelegate.glyphColor != glyphColor ||
      oldDelegate.glyphSize != glyphSize;
}
