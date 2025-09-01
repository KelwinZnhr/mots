import 'package:flutter/material.dart';
import 'pages/game_page.dart';

void main() {
  runApp(const MotsApp());
}

class MotsApp extends StatelessWidget {
  const MotsApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Wordle-like dark theme
    final scheme = const ColorScheme.dark(
      primary: Color(0xFF6AAA64), // correct green
      secondary: Color(0xFFC9B458), // present yellow
      surface: Color(0xFF121213),
      surfaceContainer: Color(0xFF1A1A1B),
      surfaceContainerHighest: Color(0xFF3A3A3C), // tile border / absent
      onPrimary: Colors.white,
      onSurface: Colors.white,
    );
    return MaterialApp(
      title: 'Mots',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: scheme,
        scaffoldBackgroundColor: scheme.surface,
        useMaterial3: true,
        textTheme: const TextTheme(
          headlineSmall: TextStyle(
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
          ),
          titleMedium: TextStyle(fontWeight: FontWeight.w600),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF121213),
          foregroundColor: Colors.white,
          centerTitle: true,
          elevation: 0,
        ),
      ),
      home: const GamePage(),
    );
  }
}
