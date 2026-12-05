import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rencontre/app/preferences/app_preferences.dart';
import 'package:rencontre/app/preferences/preferences_controller.dart';
import 'package:rencontre/app/preferences/preferences_repository.dart';
import 'package:rencontre/core/config/app_config.dart';
import 'package:rencontre/core/config/reference_catalog.dart';
import 'package:rencontre/core/network/api_client.dart';
import 'package:rencontre/core/network/app_failure.dart';
import 'package:rencontre/core/validation/input_validation.dart';
import 'package:rencontre/features/profiles/profile_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'locale resolution follows supported device preferences with French fallback',
    () {
      const supported = [Locale('fr'), Locale('en'), Locale('ar')];
      expect(
        resolveAppLocale([
          const Locale('de'),
          const Locale('ar', 'MA'),
        ], supported),
        const Locale('ar'),
      );
      expect(
        resolveAppLocale([const Locale('es')], supported),
        const Locale('fr'),
      );
      expect(resolveAppLocale(null, supported), const Locale('fr'));
    },
  );
  test('unknown stored preferences safely follow the system', () async {
    SharedPreferences.setMockInitialValues({
      'rencontre.locale': 'xx',
      'rencontre.theme': 'unknown',
    });
    final repo = PreferencesRepository(await SharedPreferences.getInstance());
    expect(repo.load().languageCode, isNull);
    expect(repo.load().themeMode, ThemeMode.system);
  });
  test(
    'rapid preference selections persist in order and survive container recreation',
    () async {
      SharedPreferences.setMockInitialValues({});
      final repo = PreferencesRepository(await SharedPreferences.getInstance());
      final container = ProviderContainer(
        overrides: [preferencesRepositoryProvider.overrideWithValue(repo)],
      );
      final controller = container.read(preferencesProvider.notifier);
      await Future.wait([
        controller.setLanguage('ar'),
        controller.setTheme(ThemeMode.dark),
        controller.setLanguage('en'),
      ]);
      container.dispose();
      final restored = repo.load();
      expect(restored.languageCode, 'en');
      expect(restored.themeMode, ThemeMode.dark);
    },
  );
  test(
    'mobile catalog carries the exact countries, languages and consent contract',
    () async {
      final catalog = await ReferenceCatalog.load();
      expect(catalog.countries.length, 250);
      expect(catalog.languages.length, 53);
      expect(catalog.consentVersion, '2026-11-15');
      expect(catalog.languageLabel('fr', 'ar'), 'الفرنسية');
      expect(
        catalog.languageLabel('historic language', 'ar'),
        'historic language',
      );
      expect(catalog.countryLabel('MA', 'en'), 'Morocco');
    },
  );
  test(
    'profile serialization preserves calendar birthdates and excludes protected fields',
    () {
      final edit = ProfileEdit(
        nickname: ' Amira ',
        gender: 'female',
        birthdate: DateTime(1990, 3, 10),
        origins: ['FR', 'MA'],
        languages: ['fr', 'ar'],
        bio: 'Draft',
        lookingFor: 'Draft',
      );
      final row = edit.toRow('auth-user');
      expect(row['birthdate'], '1990-03-10');
      expect(row['origin_country_codes'], ['FR', 'MA']);
      expect(row['nickname'], 'Amira');
      expect(row.containsKey('moderation_status'), false);
      expect(row.containsKey('bio'), false);
      expect(row.containsKey('consent_version'), false);
    },
  );
  test('nullable member fields and unknown moderation states are safe', () {
    final profile = MemberProfile.fromJson({
      'id': 'p',
      'user_id': 'u',
      'nickname': 'A',
      'gender': 'female',
      'birthdate': '1990-03-10',
      'moderation_status': 'future-state',
    });
    expect(profile.origins, isEmpty);
    expect(profile.isApproved, false);
    expect(profile.bio, '');
  });
  test('discovery filter payload uses the current array RPC contract', () {
    const filter = DiscoveryFilter(
      origins: ['FR', 'MA'],
      languages: ['fr', 'ar'],
      minAge: 25,
    );
    expect(filter.toRpc(offset: 24), {
      'p_limit': 24,
      'p_offset': 24,
      'p_origin_country_codes': ['FR', 'MA'],
      'p_languages_spoken': ['fr', 'ar'],
      'p_min_age': 25,
    });
    expect(
      const DiscoveryFilter().toRpc().containsKey('p_origin_country_codes'),
      false,
    );
    expect(filter.count, 3);
  });
  test('Arabic and Persian numeric keyboards produce the same OTP digits', () {
    expect(normalizeDigits('١٢٣٤٥٦'), '123456');
    expect(normalizeDigits('۱۲۳۴۵۶'), '123456');
  });
  test('configuration accepts only client-safe keys', () {
    AppConfig config(String key) => AppConfig(
      supabaseUrl: 'https://project.supabase.co',
      publishableKey: key,
      apiUrl: 'https://api.example',
      siteUrl: 'https://web.example',
    );
    expect(config('sb_publishable_test').isConfigured, true);
    expect(config('sb_secret_test').isConfigured, false);
    final encoded = base64Url.encode(utf8.encode('{"role":"service_role"}'));
    expect(config('header.$encoded.signature').isConfigured, false);
    expect(const AppConfig().isConfigured, false);
  });
  test(
    'API attaches the current token each time without a content type on GET',
    () async {
      var token = 'first';
      final calls = <http.Request>[];
      final client = ApiClient(
        baseUrl: 'https://api.example/',
        token: () async => token,
        httpClient: MockClient((request) async {
          calls.add(request);
          return http.Response('{"userId":"u"}', 200);
        }),
      );
      expect((await client.get('/health/me'))['userId'], 'u');
      token = 'refreshed';
      await client.get('/health/me');
      expect(calls.map((r) => r.headers['Authorization']), [
        'Bearer first',
        'Bearer refreshed',
      ]);
      expect(calls.first.url.toString(), 'https://api.example/health/me');
      expect(calls.first.headers.containsKey('Content-Type'), false);
    },
  );
  test('API preserves authorization and rate-limit failures', () async {
    for (final (status, kind) in [
      (401, FailureKind.unauthorized),
      (429, FailureKind.rateLimit),
    ]) {
      final client = ApiClient(
        baseUrl: 'https://api.example',
        token: () async => 'token',
        httpClient: MockClient((_) async => http.Response('{}', status)),
      );
      await expectLater(
        client.get('/health/me'),
        throwsA(isA<AppFailure>().having((e) => e.kind, 'kind', kind)),
      );
    }
  });
}
