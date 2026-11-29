import 'package:flutter/material.dart';

/// Цвета в стиле израильского флага.
class AppColors {
  static const blue = Color(0xFF0038B8); // синий флага
  static const navy = Color(0xFF0B2A6F); // основной текст
  static const surface = Color(0xFFF2F6FD); // светлые плашки
  static const surface2 = Color(0xFFE6EEFC); // плеер
  static const border = Color(0xFFD5E0F5);
  static const muted = Color(0xFF5A6B8C); // второстепенный текст
  static const onBlueSoft = Color(0xFFCFE0FF);

  /// Оттенки синего для значков станций.
  static const tiles = [
    Color(0xFF0038B8),
    Color(0xFF1E5BD8),
    Color(0xFF0B2A6F),
    Color(0xFF123E9C),
    Color(0xFF2563C9),
    Color(0xFF2F6BD6),
  ];

  static Color tileFor(String id) => tiles[id.hashCode.abs() % tiles.length];
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.blue,
    primary: AppColors.blue,
    surface: Colors.white,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.white,
    textTheme: ThemeData.light().textTheme.apply(
          bodyColor: AppColors.navy,
          displayColor: AppColors.navy,
        ),
    sliderTheme: const SliderThemeData(
      activeTrackColor: AppColors.blue,
      inactiveTrackColor: AppColors.border,
      thumbColor: AppColors.blue,
    ),
  );
}
