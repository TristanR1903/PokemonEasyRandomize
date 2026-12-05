import 'package:flutter/material.dart';
import '../screens/home_page.dart';

class RandomizerApp extends StatelessWidget {
  const RandomizerApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Pokémon Randomizer Launcher',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xff13845b),
            brightness: Brightness.light,
          ),
          useMaterial3: true,
          scaffoldBackgroundColor: const Color(0xffeaf2e6),
          cardTheme: CardThemeData(
            color: const Color(0xfffbfdf9),
            elevation: 1,
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: const BorderSide(color: Color(0xffdce8d9)),
            ),
          ),
        ),
        home: const HomePage(),
      );
}
