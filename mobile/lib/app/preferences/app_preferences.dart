import 'package:flutter/material.dart';

const supportedLanguageCodes = ['fr', 'en', 'ar'];

enum ProfileListLayout { cards, rows }

class AppPreferences {
  const AppPreferences({
    this.languageCode,
    this.themeMode = ThemeMode.system,
    this.profileListLayout = ProfileListLayout.cards,
  });
  final String? languageCode;
  final ThemeMode themeMode;
  final ProfileListLayout profileListLayout;
  Locale? get locale => languageCode == null ? null : Locale(languageCode!);
}

Locale resolveAppLocale(List<Locale>? preferred, Iterable<Locale> supported) {
  for (final candidate in preferred ?? const <Locale>[]) {
    for (final locale in supported) {
      if (locale.languageCode == candidate.languageCode) return locale;
    }
  }
  return const Locale('fr');
}
