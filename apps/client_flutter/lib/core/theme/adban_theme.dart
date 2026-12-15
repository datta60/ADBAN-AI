import 'package:material_ui/material_ui.dart';

class AdbanColors {
  // Futuristic Dark ("Obsidian Pulse")
  static const Color darkBg = Color(0xFF080C14);
  static const Color darkSurface = Color(0xFF101725);
  static const Color darkSurfaceElevated = Color(0xFF162033);
  static const Color darkBorder = Color(0xFF223049);
  static const Color darkPrimary = Color(0xFF22D3EE);
  static const Color darkSecondary = Color(0xFF818CF8);
  static const Color darkTextPrimary = Color(0xFFF1F5F9);
  static const Color darkTextSecondary = Color(0xFF94A3B8);

  // Clean Light ("Daylight Studio")
  static const Color lightBg = Color(0xFFF6F8FC);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceElevated = Color(0xFFF1F5F9);
  static const Color lightBorder = Color(0xFFE2E8F0);
  static const Color lightPrimary = Color(0xFF0284C7);
  static const Color lightSecondary = Color(0xFF4F46E5);
  static const Color lightTextPrimary = Color(0xFF0F172A);
  static const Color lightTextSecondary = Color(0xFF475569);

  // Semantic accents
  static const Color emerald = Color(0xFF10B981);
  static const Color amber = Color(0xFFF59E0B);
  static const Color crimson = Color(0xFFEF4444);
}

class AdbanTheme {
  static const String primaryFont = 'PlusJakartaSans';
  static const List<String> scriptFallbacks = [
    'NotoSansBengali',
    'NotoSansDevanagari',
  ];

  static TextStyle monoStyle({
    required Color color,
    double fontSize = 12.5,
    FontWeight fontWeight = FontWeight.w500,
  }) {
    return TextStyle(
      fontFamily: 'JetBrainsMono',
      fontFamilyFallback: scriptFallbacks,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
    );
  }

  static TextTheme _buildTextTheme(Color primary, Color secondary) {
    return TextTheme(
      displaySmall: TextStyle(
        fontFamily: primaryFont,
        fontFamilyFallback: scriptFallbacks,
        fontSize: 32,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
        height: 1.2,
        color: primary,
      ),
      headlineMedium: TextStyle(
        fontFamily: primaryFont,
        fontFamilyFallback: scriptFallbacks,
        fontSize: 24,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
        height: 1.25,
        color: primary,
      ),
      headlineSmall: TextStyle(
        fontFamily: primaryFont,
        fontFamilyFallback: scriptFallbacks,
        fontSize: 20,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        height: 1.3,
        color: primary,
      ),
      titleMedium: TextStyle(
        fontFamily: primaryFont,
        fontFamilyFallback: scriptFallbacks,
        fontSize: 16,
        fontWeight: FontWeight.w600,
        height: 1.35,
        color: primary,
      ),
      titleSmall: TextStyle(
        fontFamily: primaryFont,
        fontFamilyFallback: scriptFallbacks,
        fontSize: 14,
        fontWeight: FontWeight.w600,
        height: 1.35,
        color: primary,
      ),
      bodyLarge: TextStyle(
        fontFamily: primaryFont,
        fontFamilyFallback: scriptFallbacks,
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 1.55,
        color: primary,
      ),
      bodyMedium: TextStyle(
        fontFamily: primaryFont,
        fontFamilyFallback: scriptFallbacks,
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.5,
        color: secondary,
      ),
      labelLarge: TextStyle(
        fontFamily: primaryFont,
        fontFamilyFallback: scriptFallbacks,
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
        color: primary,
      ),
      labelMedium: TextStyle(
        fontFamily: primaryFont,
        fontFamilyFallback: scriptFallbacks,
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: secondary,
      ),
    );
  }

  static ThemeData dark() {
    const colorScheme = ColorScheme.dark(
      primary: AdbanColors.darkPrimary,
      onPrimary: Color(0xFF041822),
      secondary: AdbanColors.darkSecondary,
      onSecondary: Colors.white,
      surface: AdbanColors.darkSurface,
      onSurface: AdbanColors.darkTextPrimary,
      surfaceContainerHighest: AdbanColors.darkSurfaceElevated,
      outline: AdbanColors.darkBorder,
      error: AdbanColors.crimson,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: primaryFont,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AdbanColors.darkBg,
      textTheme: _buildTextTheme(
        AdbanColors.darkTextPrimary,
        AdbanColors.darkTextSecondary,
      ),
      dividerTheme: const DividerThemeData(
        color: AdbanColors.darkBorder,
        thickness: 1,
      ),
      cardTheme: CardThemeData(
        color: AdbanColors.darkSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AdbanColors.darkBorder, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AdbanColors.darkSurfaceElevated,
        hintStyle: const TextStyle(color: AdbanColors.darkTextSecondary),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AdbanColors.darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AdbanColors.darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: AdbanColors.darkPrimary,
            width: 1.5,
          ),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AdbanColors.darkBg,
        foregroundColor: AdbanColors.darkTextPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
    );
  }

  static ThemeData light() {
    const colorScheme = ColorScheme.light(
      primary: AdbanColors.lightPrimary,
      onPrimary: Colors.white,
      secondary: AdbanColors.lightSecondary,
      onSecondary: Colors.white,
      surface: AdbanColors.lightSurface,
      onSurface: AdbanColors.lightTextPrimary,
      surfaceContainerHighest: AdbanColors.lightSurfaceElevated,
      outline: AdbanColors.lightBorder,
      error: AdbanColors.crimson,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: primaryFont,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AdbanColors.lightBg,
      textTheme: _buildTextTheme(
        AdbanColors.lightTextPrimary,
        AdbanColors.lightTextSecondary,
      ),
      dividerTheme: const DividerThemeData(
        color: AdbanColors.lightBorder,
        thickness: 1,
      ),
      cardTheme: CardThemeData(
        color: AdbanColors.lightSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AdbanColors.lightBorder, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AdbanColors.lightSurfaceElevated,
        hintStyle: const TextStyle(color: AdbanColors.lightTextSecondary),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AdbanColors.lightBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AdbanColors.lightBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: AdbanColors.lightPrimary,
            width: 1.5,
          ),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AdbanColors.lightBg,
        foregroundColor: AdbanColors.lightTextPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
    );
  }
}
