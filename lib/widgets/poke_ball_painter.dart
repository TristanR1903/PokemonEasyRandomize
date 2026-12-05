import 'package:flutter/material.dart';

class PokeBallPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide / 2;
    final outer = Paint()..color = const Color(0xff173b2d);
    final lower = Paint()..color = const Color(0xfff8fbf5);
    final upper = Paint()..color = const Color(0xfff05a50);
    canvas.drawCircle(center, radius, outer);
    canvas.drawCircle(center, radius * 0.88, lower);
    canvas.save();
    canvas.clipPath(Path()
      ..addRect(Rect.fromLTRB(center.dx - radius, center.dy - radius,
          center.dx + radius, center.dy)));
    canvas.drawCircle(center, radius * 0.88, upper);
    canvas.restore();
    canvas.drawRect(
      Rect.fromLTRB(center.dx - radius, center.dy - radius * 0.10,
          center.dx + radius, center.dy + radius * 0.10),
      outer,
    );
    canvas.drawCircle(center, radius * 0.27, lower);
    canvas.drawCircle(center, radius * 0.16, outer);
  }

  @override
  bool shouldRepaint(covariant PokeBallPainter oldDelegate) => false;
}
