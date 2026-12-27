import 'package:flutter/material.dart';

/// Shared colors from the Spot365 Next.js workspace.
abstract final class SpotTheme {
  static const rail = Color(0xff00674f);
  static const green = Color(0xff168b61);
  static const deep = Color(0xff126c4b);
  static const wallLight = Color(0xffeef5ef);
  static const wallDark = Color(0xff111e19);
  static const softLight = Color(0xfff3f8f5);
  static const lineLight = Color(0xffe0e9e3);
  static Color wall(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? wallDark : wallLight;

  static ThemeData build(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(seedColor: green, brightness: brightness)
        .copyWith(
      primary: dark ? const Color(0xff69caa0) : green,
      onPrimary: dark ? wallDark : Colors.white,
      primaryContainer: dark ? const Color(0xff265640) : const Color(0xffd9f4e5),
      onPrimaryContainer: dark ? const Color(0xffeaf5ee) : deep,
      surface: dark ? const Color(0xff18241f) : Colors.white,
      onSurface: dark ? const Color(0xffeaf5ee) : const Color(0xff18281f),
      onSurfaceVariant: dark ? const Color(0xffa8bcb0) : const Color(0xff617169),
      outlineVariant: dark ? const Color(0xff34483b) : lineLight,
      surfaceContainerHighest: dark ? const Color(0xff24382e) : softLight,
    );
    final outline = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: scheme.outlineVariant),
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      dividerColor: scheme.outlineVariant,
      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(color: scheme.onSurface, fontSize: 19, fontWeight: FontWeight.w700),
        shape: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHighest,
        border: outline,
        enabledBorder: outline,
        focusedBorder: outline.copyWith(borderSide: BorderSide(color: scheme.primary)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
      filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
      )),
      outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        side: BorderSide(color: scheme.outlineVariant),
      )),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        side: BorderSide(color: scheme.outlineVariant),
        selectedColor: scheme.primaryContainer,
        backgroundColor: scheme.surface,
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      ),
    );
  }
}
