import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rencontre/app/preferences/preferences_controller.dart';
import 'package:rencontre/core/auth/auth_repository.dart';
import 'package:rencontre/core/network/api_client.dart';
import 'package:rencontre/core/validation/input_validation.dart';
import 'package:rencontre/features/profiles/member_repository.dart';
import 'package:rencontre/features/profiles/profile_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'test_support.dart';

final completeAttributes = ProfileAttributes.fromJson({
  'height': 170,
  'weight': 65,
  'eye_color': 'brown',
  'hair_color': 'black',
  'body_type': 'athletic',
  'education_level': 'master',
  'occupation': ' Teacher ',
  'employment_status': 'employee',
  'income_range': '2000–4000',
  'ethnicity': ' Example ',
  'religion': 'islam',
  'religiosity_level': 'practicing',
  'relationship_goal': 'marriage',
  'smoker': 'no',
  'drinker': 'never',
  'has_children': false,
  'wants_children': 'yes',
  'commune_insee_code': '75056',
  'interests': ['Reading', 'Travel'],
});

class DelayedCommunes extends FakeMembers {
  final pending = <String, Completer<List<Commune>>>{};
  @override
  Future<List<Commune>> searchCommunes(String query) {
    communeQueries.add(query);
    return (pending[query] = Completer<List<Commune>>()).future;
  }
}

Future<void> openProfile(WidgetTester tester) async {
  await tester.tap(find.text('Mon profil'));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('edit-my-profile')));
  await tester.pumpAndSettle();
}

Future<void> save(WidgetTester tester) async {
  final button = find.widgetWithText(FilledButton, 'Enregistrer');
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  test(
    'optional attributes round-trip without losing false, unknown values or nulls',
    () {
      final row = completeAttributes.toRow();
      final restored = ProfileAttributes.fromJson(row);
      expect(restored.toRow(), row);
      expect(restored.hasChildren, false);
      expect(row['occupation'], 'Teacher');
      expect(
        restored.withValue('religion', 'historic_value').religion,
        'historic_value',
      );
      expect(
        restored.withValue('occupation', '   ').toRow()['occupation'],
        null,
      );
      expect(const ProfileAttributes().hasChildren, null);
    },
  );
  test(
    'detail attributes, nullable communes and accented search terms are safe',
    () {
      final detail = ProfileDetail.fromJson({
        'id': 'p',
        'nickname': 'A',
        'age': 25,
        ...completeAttributes.toRow(),
      });
      expect(detail.attributes.interests, ['Reading', 'Travel']);
      expect(detail.attributes.hasChildren, false);
      expect(
        normalizeCommuneQuery('  Évry-Courcouronnes%_ '),
        'evry-courcouronnes',
      );
      expect(normalizeCommuneQuery('Saint-Étienne'), 'saint-etienne');
      expect(normalizeCommuneQuery('E\u0301vry'), 'evry');
      expect(Commune.fromJson({'code_insee': '75056'}).label, '75056');
    },
  );
  test(
    'repository bounds commune search and allowlists owner profile writes',
    () async {
      final requests = <http.Request>[];
      final supabase = SupabaseClient(
        'https://project.supabase.co',
        'test-publishable',
        httpClient: MockClient((request) async {
          requests.add(request);
          if (request.url.path.endsWith('/profile_photos')) {
            return http.Response(
              '[{"storage_key":"owner/photo"}]',
              200,
              request: request,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path.endsWith('/communes_fr')) {
            return http.Response(
              '[{"code_insee":"75056","nom_standard":"Paris","code_postal":"75001"}]',
              200,
              request: request,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response(
            'null',
            200,
            request: request,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(supabase.dispose);
      final api = ApiClient(
        baseUrl: 'https://api.example',
        httpClient: MockClient((_) async => http.Response('{}', 200)),
        token: () async => 'test',
      );
      final repository = SupabaseMemberRepository(supabase, api);
      expect(await repository.searchCommunes('a'), isEmpty);
      expect(requests, isEmpty);
      expect((await repository.searchCommunes('Évry')).single.code, '75056');
      expect(
        requests.single.url.queryParameters['nom_sans_accent'],
        'ilike.%evry%',
      );
      expect(requests.single.url.queryParameters['limit'], '20');
      expect(await repository.ownPhotoKeys('owner-id'), ['owner/photo']);
      expect(requests.last.url.queryParameters['profile_id'], 'eq.owner-id');
      expect(
        requests.last.url.queryParameters['order'],
        startsWith('position.asc'),
      );
      await repository.saveProfile(
        'u',
        ProfileEdit(
          nickname: 'Amina',
          gender: 'female',
          birthdate: DateTime(1990, 3, 10),
          origins: ['FR'],
          languages: ['fr'],
          bio: 'Draft',
          lookingFor: 'Marriage',
          attributes: completeAttributes,
        ),
        recordConsent: false,
        consentVersion: '2026-11-15',
      );
      final payload =
          jsonDecode(
                requests
                    .firstWhere((r) => r.url.path.endsWith('/profiles'))
                    .body,
              )
              as Map;
      expect(payload['height'], 170);
      expect(payload['has_children'], false);
      expect(payload['commune_insee_code'], '75056');
      for (final key in [
        'moderation_status',
        'deleted_at',
        'bio',
        'looking_for',
        'special_category_consent_version',
      ]) {
        expect(payload.containsKey(key), false);
      }
      expect(jsonDecode(requests.last.body), {
        'p_bio': 'Draft',
        'p_looking_for': 'Marriage',
      });
    },
  );
  testWidgets(
    'existing attributes survive editing and optional numbers validate before saving',
    (tester) async {
      final members = FakeMembers()
        ..profile = MemberProfile(
          id: 'profile-1',
          userId: 'user-1',
          nickname: 'Amira',
          gender: 'female',
          birthdate: DateTime(1990, 3, 10),
          status: 'approved',
          attributes: completeAttributes,
          consentVersion: '2026-11-15',
          commune: const Commune(
            code: '75056',
            name: 'Paris',
            postalCode: '75001',
          ),
        );
      await pumpApp(
        tester,
        members: members,
        auth: FakeAuth(
          identity: const AuthIdentity('user-1', 'a@example.test'),
        ),
      );
      await openProfile(tester);
      final height = find.byKey(const ValueKey('profile-height'));
      await tester.ensureVisible(height);
      await tester.enterText(height, '99');
      await save(tester);
      expect(members.saved, null);
      expect(
        find.text('Saisissez un nombre entier de 100 à 250.'),
        findsOneWidget,
      );
      await tester.ensureVisible(height);
      await tester.enterText(height, '١٧٥');
      await save(tester);
      expect(members.saved!.attributes.height, 175);
      expect(members.saved!.attributes.hasChildren, false);
      expect(members.saved!.attributes.religion, 'islam');
      expect(members.saved!.attributes.interests, ['Reading', 'Travel']);
    },
  );
  testWidgets(
    'city search debounces and ignores stale responses before saving selection',
    (tester) async {
      final members = DelayedCommunes();
      await pumpApp(
        tester,
        members: members,
        auth: FakeAuth(
          identity: const AuthIdentity('user-1', 'a@example.test'),
        ),
      );
      await openProfile(tester);
      if (find.byKey(const ValueKey('edit-my-profile')).evaluate().isNotEmpty) {
        await tester.tap(find.byKey(const ValueKey('edit-my-profile')));
        await tester.pumpAndSettle();
      }
      final choose = find.byKey(const ValueKey('choose-city'));
      await tester.ensureVisible(choose);
      await tester.tap(choose);
      await tester.pumpAndSettle();
      final search = find.byKey(const ValueKey('commune-search'));
      await tester.enterText(search, 'Pa');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.enterText(search, 'Lyon');
      await tester.pump(const Duration(milliseconds: 350));
      members.pending['Lyon']!.complete([
        const Commune(code: '69123', name: 'Lyon'),
      ]);
      await tester.pumpAndSettle();
      members.pending['Pa']!.complete([
        const Commune(code: '75056', name: 'Paris'),
      ]);
      await tester.pumpAndSettle();
      expect(find.text('Paris'), findsNothing);
      await tester.tap(find.widgetWithText(ListTile, 'Lyon'));
      await tester.pumpAndSettle();
      await save(tester);
      expect(members.saved!.attributes.communeInseeCode, '69123');
    },
  );
  testWidgets(
    'new profile fields retain drafts across locale and theme changes',
    (tester) async {
      final harness = await pumpApp(
        tester,
        auth: FakeAuth(
          identity: const AuthIdentity('user-1', 'a@example.test'),
        ),
      );
      await openProfile(tester);
      final occupation = find.byKey(const ValueKey('profile-occupation'));
      await tester.ensureVisible(occupation);
      await tester.enterText(occupation, 'Teacher');
      await harness.container
          .read(preferencesProvider.notifier)
          .setLanguage('ar');
      await harness.container
          .read(preferencesProvider.notifier)
          .setTheme(ThemeMode.dark);
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextFormField>(occupation).controller!.text,
        'Teacher',
      );
      expect(find.text('المهنة'), findsOneWidget);
      expect(Directionality.of(tester.element(occupation)), TextDirection.rtl);
      expect(Theme.of(tester.element(occupation)).brightness, Brightness.dark);
    },
  );
  testWidgets(
    'localized choices save stable codes and empty fields stay nullable',
    (tester) async {
      final harness = await pumpApp(
        tester,
        auth: FakeAuth(
          identity: const AuthIdentity('user-1', 'a@example.test'),
        ),
      );
      await openProfile(tester);
      final religion = find.byKey(const ValueKey('profile-religion-null'));
      await tester.ensureVisible(religion);
      await tester.tap(religion);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Islam').last);
      await tester.pumpAndSettle();
      final interest = find.byKey(const ValueKey('profile-interest'));
      await tester.ensureVisible(interest);
      await tester.enterText(interest, 'Lecture');
      final add = find.widgetWithText(
        OutlinedButton,
        'Ajouter un centre d’intérêt',
      );
      await tester.ensureVisible(add);
      await tester.tap(add);
      await tester.pumpAndSettle();
      await save(tester);
      expect(harness.members.saved!.attributes.religion, 'islam');
      expect(harness.members.saved!.attributes.interests, ['Lecture']);
      expect(harness.members.saved!.attributes.hasChildren, null);
    },
  );
  for (final locale in ['fr', 'en', 'ar']) {
    for (final mode in ['light', 'dark']) {
      testWidgets(
        '$locale complete profile supports large text in $mode mode',
        (tester) async {
          tester.view.physicalSize = const Size(320, 640);
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = 2;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
            tester.platformDispatcher.clearTextScaleFactorTestValue();
          });
          await pumpApp(
            tester,
            auth: FakeAuth(
              identity: const AuthIdentity('user-1', 'a@example.test'),
            ),
            members: FakeMembers()..profile = member(status: 'pending'),
            preferences: {'rencontre.locale': locale, 'rencontre.theme': mode},
          );
          await tester.tap(find.byKey(const ValueKey('edit-my-profile')));
          await tester.pumpAndSettle();
          final field = find.byKey(const ValueKey('profile-height'));
          await tester.ensureVisible(field);
          final context = tester.element(field);
          expect(
            Directionality.of(context),
            locale == 'ar' ? TextDirection.rtl : TextDirection.ltr,
          );
          expect(
            Theme.of(context).brightness,
            mode == 'dark' ? Brightness.dark : Brightness.light,
          );
          expect(tester.takeException(), null);
        },
      );
    }
  }
  testWidgets('city picker scrolls with the keyboard open at large text size', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.view.resetViewInsets();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });
    await pumpApp(
      tester,
      auth: FakeAuth(identity: const AuthIdentity('user-1', 'a@example.test')),
      members: FakeMembers()..profile = member(status: 'pending'),
      preferences: {'rencontre.locale': 'ar', 'rencontre.theme': 'dark'},
    );
    await tester.tap(find.byKey(const ValueKey('edit-my-profile')));
    await tester.pumpAndSettle();
    final choose = find.byKey(const ValueKey('choose-city'));
    await tester.ensureVisible(choose);
    await tester.tap(choose);
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    final search = find.byKey(const ValueKey('commune-search'));
    await tester.ensureVisible(search);
    await tester.enterText(search, 'Paris');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    final result = find.widgetWithText(ListTile, 'Paris · 75001');
    await tester.scrollUntilVisible(
      result,
      100,
      scrollable: find
          .descendant(
            of: find.byKey(const ValueKey('commune-results')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(tester.takeException(), null);
    await tester.tap(result);
    await tester.pumpAndSettle();
  });
}
