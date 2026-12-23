import 'package:flutter/material.dart';

/// Bottle green for the shop, turmeric for "look at this", red only for trouble.
abstract final class C {
  static const green = Color(0xFF0B6B4B);
  static const deep = Color(0xFF0C3B2E);
  static const mint = Color(0xFFDDF0E6);
  static const paper = Color(0xFFF3F6F2);
  static const line = Color(0xFFDDE4DD);
  static const ink = Color(0xFF14241D);
  static const soft = Color(0xFF56665D);
  static const haldi = Color(0xFFF2B233);
  static const haldiBg = Color(0xFFFDF1D3);
  static const haldiInk = Color(0xFF7A4F00);
  static const red = Color(0xFFB3261E);
  static const redBg = Color(0xFFFBE6E3);
}

const figures = [FontFeature.tabularFigures()];

/// Onest has no Urdu letters.
const _urdu = ['Vazirmatn'];
const _joined = TextStyle(letterSpacing: 0);

final theme = () {
  final scheme = ColorScheme.fromSeed(seedColor: C.green).copyWith(
    primary: C.green, onPrimary: Colors.white, primaryContainer: C.mint, onPrimaryContainer: C.deep,
    surface: Colors.white, onSurface: C.ink, onSurfaceVariant: C.soft, outline: const Color(0xFF8A988F),
    outlineVariant: C.line, error: C.red, errorContainer: C.redBg, onErrorContainer: C.red,
    secondaryContainer: C.mint, onSecondaryContainer: C.deep, surfaceTint: Colors.transparent,
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  const label = TextStyle(fontFamily: 'Onest', fontFamilyFallback: _urdu, fontSize: 15, fontWeight: FontWeight.w600);
  OutlineInputBorder border(Color c, [double w = 1]) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c, width: w));
  return ThemeData(
    colorScheme: scheme,
    fontFamily: 'Onest', fontFamilyFallback: _urdu,
    // Spaced letters would break Urdu's joined words.
    textTheme: const TextTheme(
      displayLarge: _joined, displayMedium: _joined, displaySmall: _joined, headlineLarge: _joined, headlineMedium: _joined,
      headlineSmall: _joined, titleLarge: _joined, titleMedium: _joined, titleSmall: _joined, bodyLarge: _joined,
      bodyMedium: _joined, bodySmall: _joined, labelLarge: _joined, labelMedium: _joined, labelSmall: _joined,
    ),
    scaffoldBackgroundColor: C.paper,
    dividerTheme: const DividerThemeData(color: C.line, space: 1, thickness: 1),
    appBarTheme: const AppBarTheme(
      backgroundColor: C.paper, scrolledUnderElevation: 0, centerTitle: false,
      titleTextStyle: TextStyle(fontFamily: 'Onest', fontFamilyFallback: _urdu, fontSize: 21, fontWeight: FontWeight.w700, color: C.ink),
    ),
    listTileTheme: const ListTileThemeData(
      titleTextStyle: TextStyle(fontFamily: 'Onest', fontFamilyFallback: _urdu, fontSize: 15.5, fontWeight: FontWeight.w600, color: C.ink),
      subtitleTextStyle: TextStyle(fontFamily: 'Onest', fontFamilyFallback: _urdu, fontSize: 13.5, height: 1.4, color: C.soft),
      leadingAndTrailingTextStyle: TextStyle(
          fontFamily: 'Onest', fontFamilyFallback: _urdu, fontSize: 15, fontWeight: FontWeight.w600, color: C.ink, fontFeatures: figures),
    ),
    filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(64, 48), shape: shape, textStyle: label)),
    outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
            minimumSize: const Size(64, 48), shape: shape, textStyle: label, side: const BorderSide(color: C.line))),
    textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(minimumSize: const Size(48, 48), shape: shape, textStyle: label)),
    inputDecorationTheme: InputDecorationTheme(
      filled: true, fillColor: Colors.white, labelStyle: const TextStyle(color: C.soft),
      border: border(C.line), enabledBorder: border(C.line), focusedBorder: border(C.green, 2),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
          minimumSize: const Size(48, 48), backgroundColor: Colors.white, side: const BorderSide(color: C.line),
          textStyle: label.copyWith(fontSize: 14), shape: shape,
          selectedBackgroundColor: C.deep, selectedForegroundColor: Colors.white),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.white, selectedColor: C.deep, side: const BorderSide(color: C.line),
      shape: const StadiumBorder(), showCheckmark: false,
      labelStyle: label.copyWith(fontSize: 13.5, color: C.ink),
      secondaryLabelStyle: label.copyWith(fontSize: 13.5, color: Colors.white),
    ),
    dialogTheme: DialogThemeData(
        backgroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
    bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white, showDragHandle: true, constraints: BoxConstraints(maxWidth: 560)),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: Colors.white, indicatorColor: C.mint, height: 68,
      labelTextStyle: WidgetStatePropertyAll(
          TextStyle(fontFamily: 'Onest', fontFamilyFallback: _urdu, fontSize: 12, fontWeight: FontWeight.w600, color: C.ink)),
    ),
    snackBarTheme: const SnackBarThemeData(backgroundColor: C.deep, behavior: SnackBarBehavior.floating),
  );
}();
