import 'package:flutter/material.dart';
import 'poke_ball_painter.dart';

class PokeBall extends StatelessWidget {
  const PokeBall({required this.size, super.key});

  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(size),
        painter: PokeBallPainter(),
      );
}
