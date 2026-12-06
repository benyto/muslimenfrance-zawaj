import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app_preferences.dart';

class PreferencesRepository {
  PreferencesRepository(this.storage);
  final SharedPreferences storage;
  static const localeKey = 'rencontre.locale';
  static const themeKey = 'rencontre.theme';
  static const profileListLayoutKey = 'rencontre.profile-list-layout';

  AppPreferences load() {
    final code = storage.getString(localeKey);
    final theme = storage.getString(themeKey);
    return AppPreferences(
      profileListLayout:
          ProfileListLayout.values
              .where(
                (value) =>
                    value.name == storage.getString(profileListLayoutKey),
              )
              .firstOrNull ??
          ProfileListLayout.cards,
      languageCode: supportedLanguageCodes.contains(code) ? code : null,
      themeMode:
          ThemeMode.values.where((value) => value.name == theme).firstOrNull ??
          ThemeMode.system,
    );
  }

  Future<void> save(AppPreferences value) async {
    final localeSaved = value.languageCode == null
        ? await storage.remove(localeKey)
        : await storage.setString(localeKey, value.languageCode!);
    final themeSaved = await storage.setString(themeKey, value.themeMode.name);
    final layoutSaved = await storage.setString(
      profileListLayoutKey,
      value.profileListLayout.name,
    );
    if (!localeSaved || !themeSaved || !layoutSaved) {
      throw StateError('PREFERENCE_SAVE_FAILED');
    }
  }
}
