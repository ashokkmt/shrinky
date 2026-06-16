import 'package:flutter/material.dart';

class AppTheme {
  static const Color background = Color(0xFF13151E);
  static const Color panel = Color(0xFF1B1E28);
  static const Color primary = Color(0xFF00D8D6);
  static const Color activeBlue = Color(0xFF2A427A);
  static const Color border = Color(0xFF2A2E3D);

  static ThemeData get lightTheme => darkTheme;

  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: background,
      primaryColor: primary,
      colorScheme: const ColorScheme.dark(
        primary: primary,
        secondary: activeBlue,
        surface: panel,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: panel,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
      ),
      useMaterial3: true,
    );
  }
}
