import 'package:flutter/material.dart';

const supportedLanguageCodes = ['fr', 'en', 'ar'];

class AppPreferences {
  const AppPreferences({this.languageCode, this.themeMode = ThemeMode.system});
  final String? languageCode;
  final ThemeMode themeMode;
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
