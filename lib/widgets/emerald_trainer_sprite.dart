import 'package:flutter/material.dart';
import 'trainer_painter.dart';

class EmeraldTrainerSprite extends StatelessWidget {
  const EmeraldTrainerSprite({required this.isFemale, super.key});
  final bool isFemale;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 152,
        height: 152,
        child: Image.network(
          'https://play.pokemonshowdown.com/sprites/trainers/${isFemale ? 'may-e' : 'brendan-e'}.png',
          filterQuality: FilterQuality.none,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) =>
              CustomPaint(painter: TrainerPainter(isFemale)),
        ),
      );
}
