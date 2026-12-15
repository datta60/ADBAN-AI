import 'package:material_ui/material_ui.dart';

class AdbanBrand {
  static const String name = 'ADBAN AI';
  static const String meaning = 'Arnob Datta · Bangladesh';
  static const String tagline = 'Your Personal Intelligence';
  static const String origin = 'Bangladesh';
  static const int currentPhase = 1;
}

/// Strictly enforced supported languages: English (en), Bangla (bn), Hindi (hi).
enum SupportedLanguage {
  en(
    code: 'en',
    englishName: 'English',
    nativeName: 'English',
    regionNote: 'International · Default',
    samplePhrase: 'Good morning, Arnob. All systems are ready.',
  ),
  bn(
    code: 'bn',
    englishName: 'Bangla',
    nativeName: 'বাংলা',
    regionNote: 'Bangladesh-First (bn-BD) · Banglish Ready',
    samplePhrase: 'শুভ সকাল, অর্ণব। আপনার ব্যক্তিগত সহকারী প্রস্তুত।',
  ),
  hi(
    code: 'hi',
    englishName: 'Hindi',
    nativeName: 'हिन्दी',
    regionNote: 'Standard Devanagari',
    samplePhrase: 'सुप्रभात, अर्णब। आपका व्यक्तिगत सहायक तैयार है।',
  );

  const SupportedLanguage({
    required this.code,
    required this.englishName,
    required this.nativeName,
    required this.regionNote,
    required this.samplePhrase,
  });

  final String code;
  final String englishName;
  final String nativeName;
  final String regionNote;
  final String samplePhrase;

  Locale get locale => Locale(code);

  static SupportedLanguage fromCode(String? code) {
    return SupportedLanguage.values.firstWhere(
      (lang) => lang.code == code,
      orElse: () => SupportedLanguage.en,
    );
  }
}

enum AppThemePreference {
  dark,
  light,
  system;

  ThemeMode get themeMode {
    switch (this) {
      case AppThemePreference.dark:
        return ThemeMode.dark;
      case AppThemePreference.light:
        return ThemeMode.light;
      case AppThemePreference.system:
        return ThemeMode.system;
    }
  }
}

enum ProactivityLevel { off, balanced, proactive }

enum BanglishResponseMode { banglaScript, matchUser }
