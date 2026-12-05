import 'package:flutter/material.dart';

class TrainerPainter extends CustomPainter {
  const TrainerPainter(this.isFemale);
  final bool isFemale;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 24, sy = size.height / 34;
    void block(int x, int y, int w, int h, Color color) {
      canvas.drawRect(Rect.fromLTWH(x * sx, y * sy, w * sx, h * sy),
          Paint()..color = color);
    }

    const outline = Color(0xff243b42),
        skin = Color(0xffffc98f),
        shirt = Color(0xff16875c),
        pants = Color(0xff31536b),
        white = Color(0xfff4f4e8),
        red = Color(0xffdf564b);
    // Compact pixel-art trainer inspired by the Emerald-era player sprites.
    block(6, 3, 12, 2, outline);
    block(4, 5, 16, 2, white);
    block(7, 5, 10, 1, red);
    block(7, 7, 10, 1, outline);
    block(6, 8, 12, 7, skin);
    block(5, 9, 2, 5, outline);
    block(17, 9, 2, 5, outline);
    block(8, 10, 2, 1, outline);
    block(14, 10, 2, 1, outline);
    block(10, 13, 4, 1, Color(0xffb46e64));
    if (isFemale) {
      block(5, 9, 2, 8, const Color(0xffa74436));
      block(17, 9, 2, 8, const Color(0xffa74436));
      block(6, 14, 12, 3, const Color(0xffd97745));
    }
    block(8, 15, 8, 2, skin);
    block(5, 17, 14, 8, shirt);
    block(3, 18, 3, 7, skin);
    block(18, 18, 3, 7, skin);
    block(7, 25, 4, 6, pants);
    block(13, 25, 4, 6, pants);
    block(6, 31, 6, 2, outline);
    block(12, 31, 6, 2, outline);
    block(5, 19, 3, 2, white);
    block(16, 19, 3, 2, white);
    block(10, 18, 4, 5, Color(0xffc33f45));
  }

  @override
  bool shouldRepaint(covariant TrainerPainter oldDelegate) =>
      oldDelegate.isFemale != isFemale;
}
