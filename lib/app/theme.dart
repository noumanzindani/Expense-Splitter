import 'package:flutter/material.dart';

/// App theming. Material 3 with a single seed color; light + dark variants are
/// derived so the app follows the system setting.
class AppTheme {
  const AppTheme._();

  static const Color _seed = Color(0xFF2E7D6B); // teal-green

  static ThemeData light() => _base(Brightness.light);
  static ThemeData dark() => _base(Brightness.dark);

  static ThemeData _base(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: _seed,
      brightness: brightness,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      appBarTheme: const AppBarTheme(centerTitle: false),
    );
  }
}
