import 'package:flutter/material.dart';

class GameColors {
  // Main background gradients
  static const Color bgPurple = Color(0xFF6A11CB);
  static const Color bgBlue = Color(0xFF2575FC);
  
  static const LinearGradient mainGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [bgPurple, bgBlue],
  );

  static const LinearGradient candyPinkGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFF758C), Color(0xFFFF7EB3)],
  );

  static const LinearGradient candyPurpleGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFB190DF), Color(0xFF8E60D4)],
  );

  static const Color gold = Color(0xFFFFD700);
  static const Color starYellow = Color(0xFFFFE135);
}

class GameTheme {
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      fontFamily: 'SuperAdorable',
      textTheme: const TextTheme(
        displayLarge: TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.white, shadows: [
          Shadow(offset: Offset(2, 2), blurRadius: 4, color: Colors.black26),
        ]),
        bodyMedium: TextStyle(fontSize: 18, color: Colors.white),
      ),
    );
  }
}
