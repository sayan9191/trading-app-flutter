import 'package:flutter/material.dart';

import '../data/market/quote.dart';
import 'money.dart';

abstract final class AppColors {
  static const up = Color(0xFF26A69A);
  static const down = Color(0xFFEF5350);
  static const flat = Color(0xFF9E9E9E);

  static Color forChange(Money change) =>
      change.isPositive ? up : (change.isNegative ? down : flat);

  static Color forDirection(TickDirection d) => switch (d) {
        TickDirection.up => up,
        TickDirection.down => down,
        TickDirection.flat => flat,
      };
}

abstract final class AppText {
  /// Tabular (fixed-width) digits so columns of numbers don't jitter as
  /// prices change.
  static const List<FontFeature> tabular = [FontFeature.tabularFigures()];

  static const TextStyle number = TextStyle(fontFeatures: tabular);
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF3F51B5),
    brightness: Brightness.dark,
  );
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    visualDensity: VisualDensity.compact,
    listTileTheme: const ListTileThemeData(dense: true),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
