import 'package:flutter/material.dart';

class EmvColors {
  static const accent = Color(0xFFFF8A00);
  // Palette "bleu d'architecte" (cyanotype) : fond bleu profond, traits blancs.
  static const background = Color(0xFF0B2E5C);
  static const surface = Color(0xFF113A70);
  static const surfaceHigh = Color(0xFF17478A);
  static const partStroke = Color(0xFFF4F8FF);
  static const partFill = Color(0xFF2A5A9C);
  static const guide = Color(0xFF9DB9E8);
  static const label = Color(0xFFE6EEFB);
  static const grid = Color(0xFF3B6DB3);

  /// Rouge éclairci : lisible (contraste AA) en texte sur les fonds bleus.
  static const danger = Color(0xFFFF8F92);

  static Color severity(int s) => switch (s) {
        >= 3 => danger,
        2 => accent,
        _ => const Color(0xFF4CC38A),
      };
}

/// Rayons d'arrondi communs aux composants.
class EmvShape {
  static const double card = 20;
  static const double control = 14;
}

/// Thème unique, volontairement sombre : les planches sont des « bleus
/// d'architecte » et de nombreux textes sont écrits en blanc en dur.
ThemeData buildTheme() {
  const onSurface = Color(0xFFF4F8FF);
  const onSurfaceVariant = Color(0xFFC3D3EC);
  final scheme = ColorScheme.fromSeed(
    seedColor: EmvColors.background,
    brightness: Brightness.dark,
  ).copyWith(
    primary: EmvColors.accent,
    onPrimary: Colors.black,
    primaryContainer: EmvColors.accent,
    onPrimaryContainer: Colors.black,
    secondary: EmvColors.accent,
    onSecondary: Colors.black,
    // Sélections (puces, boutons segmentés) : bleu pâle, texte bleu nuit.
    secondaryContainer: const Color(0xFFD6E3FF),
    onSecondaryContainer: EmvColors.background,
    surface: EmvColors.surface,
    onSurface: onSurface,
    onSurfaceVariant: onSurfaceVariant,
    surfaceContainerLowest: EmvColors.background,
    surfaceContainerLow: EmvColors.surface,
    surfaceContainer: EmvColors.surface,
    surfaceContainerHigh: EmvColors.surface,
    surfaceContainerHighest: EmvColors.surfaceHigh,
    outline: const Color(0xFF7F9CC7),
    outlineVariant: EmvColors.grid,
  );
  final controlShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(EmvShape.control));
  const buttonSize = Size(64, 48);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: EmvColors.background,
    textTheme: const TextTheme(
      headlineSmall: TextStyle(fontWeight: FontWeight.w700),
      titleLarge: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
      titleMedium: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: EmvColors.background,
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: EmvColors.surface,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EmvShape.card)),
    ),
    expansionTileTheme: const ExpansionTileThemeData(
      shape: Border(),
      collapsedShape: Border(),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
          minimumSize: buttonSize, shape: controlShape),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
          minimumSize: buttonSize, shape: controlShape),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: EmvColors.surface,
      elevation: 0,
      indicatorColor: EmvColors.accent,
      iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? Colors.black
              : onSurfaceVariant)),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontSize: 12,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: selected ? Colors.white : onSurfaceVariant,
        );
      }),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: EmvColors.surfaceHigh,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(EmvShape.control),
        borderSide: BorderSide.none,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: EmvColors.surface,
      showDragHandle: true,
    ),
    dividerColor: Colors.white12,
  );
}
