import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app_preferences.dart';
import 'preferences_repository.dart';

final preferencesRepositoryProvider = Provider<PreferencesRepository>(
  (ref) => throw StateError('Bootstrap required'),
);
final preferencesProvider =
    NotifierProvider<PreferencesController, AppPreferences>(
      PreferencesController.new,
    );

class PreferencesController extends Notifier<AppPreferences> {
  Future<void> _pending = Future.value();
  @override
  AppPreferences build() => ref.watch(preferencesRepositoryProvider).load();

  Future<void> setLanguage(String? code) {
    if (code != null && !supportedLanguageCodes.contains(code)) {
      return Future.value();
    }
    return _save(
      AppPreferences(
        languageCode: code,
        themeMode: state.themeMode,
        profileListLayout: state.profileListLayout,
      ),
    );
  }

  Future<void> setTheme(ThemeMode mode) => _save(
    AppPreferences(
      languageCode: state.languageCode,
      themeMode: mode,
      profileListLayout: state.profileListLayout,
    ),
  );

  Future<void> setProfileListLayout(ProfileListLayout layout) => _save(
    AppPreferences(
      languageCode: state.languageCode,
      themeMode: state.themeMode,
      profileListLayout: layout,
    ),
  );

  Future<void> _save(AppPreferences next) {
    state = next;
    // Serialize writes so fast consecutive selections persist in their UI order.
    final operation = _pending.then(
      (_) => ref.read(preferencesRepositoryProvider).save(next),
    );
    _pending = operation.catchError((Object _) {});
    return operation;
  }
}
