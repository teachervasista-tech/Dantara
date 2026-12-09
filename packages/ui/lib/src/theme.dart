import 'package:flutter/material.dart';

/// Dantara design tokens. Calm clinical teal, warm accent for money/actions.
abstract final class DantaraColors {
  static const seed = Color(0xFF0F766E);
  static const caries = Color(0xFFDC2626);
  static const restoration = Color(0xFF2563EB);
  static const planned = Color(0xFFF59E0B);
  static const completed = Color(0xFF16A34A);
  static const missing = Color(0xFF6B7280);
  static const toothFill = Color(0xFFFFFFFF);
  static const toothStroke = Color(0xFF9CA3AF);
}

abstract final class DantaraTheme {
  static ThemeData light() => _base(Brightness.light);
  static ThemeData dark() => _base(Brightness.dark);

  static ThemeData _base(Brightness b) {
    final scheme = ColorScheme.fromSeed(seedColor: DantaraColors.seed, brightness: b);
    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      visualDensity: VisualDensity.standard,
      inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
    );
  }
}

/// Breakpoints for adaptive layouts: phone, tablet (front desk), desktop web console.
enum ScreenSize {
  compact,
  medium,
  expanded;

  static ScreenSize of(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    if (w < 600) return compact;
    if (w < 1024) return medium;
    return expanded;
  }
}
