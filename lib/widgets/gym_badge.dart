import 'package:flutter/material.dart';

class GymBadge extends StatelessWidget {
  const GymBadge(
      {required this.index,
      required this.earned,
      required this.english,
      super.key});
  final int index;
  final bool earned;
  final bool english;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: (english
            ? [
                'Stone',
                'Knuckle',
                'Dynamo',
                'Heat',
                'Balance',
                'Feather',
                'Mind',
                'Rain'
              ]
            : [
                'Stein',
                'Knöchel',
                'Dynamo',
                'Hitze',
                'Balance',
                'Feder',
                'Geist',
                'Schauer'
              ])[index],
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 30,
          height: 30,
          decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: earned ? const Color(0xffd7efe0) : const Color(0xffedf0eb),
              border: Border.all(
                  color: earned
                      ? const Color(0xff8fc7a0)
                      : const Color(0xffd8ded6))),
          child: ClipRect(
            child: SizedBox(
              width: 30,
              height: 30,
              child: OverflowBox(
                alignment: Alignment.centerLeft,
                minWidth: 240,
                maxWidth: 240,
                minHeight: 30,
                maxHeight: 30,
                child: Transform.translate(
                  offset: Offset(-index * 30.0, 0),
                  child: Opacity(
                    opacity: earned ? 1 : 0.38,
                    child: ColorFiltered(
                      colorFilter: ColorFilter.matrix(earned
                          ? const [
                              1,
                              0,
                              0,
                              0,
                              0,
                              0,
                              1,
                              0,
                              0,
                              0,
                              0,
                              0,
                              1,
                              0,
                              0,
                              0,
                              0,
                              0,
                              1,
                              0,
                            ]
                          : const [
                              0.2126,
                              0.7152,
                              0.0722,
                              0,
                              0,
                              0.2126,
                              0.7152,
                              0.0722,
                              0,
                              0,
                              0.2126,
                              0.7152,
                              0.0722,
                              0,
                              0,
                              0,
                              0,
                              0,
                              1,
                              0,
                            ]),
                      child: Image.asset(
                        'assets/hoenn_badges.png',
                        width: 240,
                        height: 30,
                        fit: BoxFit.fill,
                        filterQuality: FilterQuality.none,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}
