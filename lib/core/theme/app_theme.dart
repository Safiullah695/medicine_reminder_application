import 'package:flutter/material.dart';

abstract final class AppTheme {
  static const Color green = Color(0xFF168B69);
  static const Color ink = Color(0xFF17352E);
  static const Color muted = Color(0xFF758A83);
  static const Color background = Color(0xFFF7FAF8);

  static ThemeData get light {
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: background,
      colorScheme: ColorScheme.fromSeed(
        seedColor: green,
        surface: background,
      ),
      fontFamily: 'Roboto',
    );
  }
}
