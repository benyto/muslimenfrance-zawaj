import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rencontre/app/preferences/preferences_controller.dart';
import 'package:rencontre/app/router.dart';
import 'package:rencontre/core/auth/auth_repository.dart';
import 'package:rencontre/core/network/app_failure.dart';
import 'test_support.dart';

void main() {
  for (final code in ['123456', '12345678', '1234567890']) {
    testWidgets('OTP request and verification submit all digits of $code', (
      tester,
    ) async {
      final harness = await pumpApp(tester);
      await tester.enterText(
        find.byKey(const ValueKey('email')),
        'alice@example.test',
      );
      await tester.ensureVisible(find.text('Recevoir un code'));
      await tester.ensureVisible(find.text('Recevoir un code'));
      await tester.tap(find.text('Recevoir un code'));
      await tester.pumpAndSettle();
      expect(harness.auth.requests, ['alice@example.test']);
      expect(find.text('Vérifiez votre boîte mail'), findsOneWidget);
      expect(find.text('Renvoyer dans 60 s'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('otp')), code);
      await tester.ensureVisible(find.text('Valider le code'));
      await tester.tap(find.text('Valider le code'));
      await tester.pumpAndSettle();
      expect(harness.auth.verifications, [('alice@example.test', code)]);
      expect(find.text('Yasmine'), findsOneWidget);
    });
  }
  testWidgets(
    'expired OTP keeps the member on the code form with a localized error',
    (tester) async {
      final auth = FakeAuth()
        ..verificationFailure = const AppFailure(FailureKind.expiredCode);
      await pumpApp(tester, auth: auth);
      await tester.enterText(
        find.byKey(const ValueKey('email')),
        'alice@example.test',
      );
      await tester.ensureVisible(find.text('Recevoir un code'));
      await tester.tap(find.text('Recevoir un code'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('otp')), '12345678');
      await tester.ensureVisible(find.text('Valider le code'));
      await tester.tap(find.text('Valider le code'));
      await tester.pumpAndSettle();
      expect(
        find.text('Ce code est invalide ou a expiré. Demandez-en un nouveau.'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('otp')), findsOneWidget);
    },
  );

  testWidgets(
    'missing profiles enter onboarding and pending profiles cannot discover',
    (tester) async {
      final backend = FakeMembers()..profile = null;
      await pumpApp(
        tester,
        auth: FakeAuth(
          identity: const AuthIdentity('user-1', 'a@example.test'),
        ),
        members: backend,
      );
      expect(find.text('Faisons connaissance'), findsOneWidget);
      expect(backend.calls, isEmpty);
    },
  );

  testWidgets(
    'unapproved profiles retain settings access without requesting discovery',
    (tester) async {
      final backend = FakeMembers()..profile = member(status: 'pending');
      await pumpApp(
        tester,
        auth: FakeAuth(
          identity: const AuthIdentity('user-1', 'a@example.test'),
        ),
        members: backend,
      );
      expect(
        find.text('Votre profil est en cours de vérification'),
        findsOneWidget,
      );
      expect(backend.calls, isEmpty);
      await tester.tap(find.text('Paramètres'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('language-selector')), findsOneWidget);
    },
  );

  testWidgets(
    'profile lookup errors show retry instead of creating a new profile',
    (tester) async {
      final backend = FakeMembers()
        ..profileError = const AppFailure(FailureKind.network);
      await pumpApp(
        tester,
        auth: FakeAuth(
          identity: const AuthIdentity('user-1', 'a@example.test'),
        ),
        members: backend,
      );
      expect(
        find.text('Vérifiez votre connexion et réessayez.'),
        findsOneWidget,
      );
      expect(find.text('Faisons connaissance'), findsNothing);
    },
  );

  testWidgets(
    'locale and theme switches preserve router and unsaved profile fields',
    (tester) async {
      final harness = await pumpApp(
        tester,
        auth: FakeAuth(
          identity: const AuthIdentity('user-1', 'a@example.test'),
        ),
      );
      await tester.tap(find.text('Mon profil'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('edit-my-profile')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('profile-nickname')),
        'Draft name',
      );
      final router = harness.container.read(routerProvider);
      await harness.container
          .read(preferencesProvider.notifier)
          .setLanguage('ar');
      await harness.container
          .read(preferencesProvider.notifier)
          .setTheme(ThemeMode.dark);
      await tester.pumpAndSettle();
      expect(identical(harness.container.read(routerProvider), router), true);
      final field = tester.widget<TextFormField>(
        find.byKey(const ValueKey('profile-nickname')),
      );
      expect(field.controller!.text, 'Draft name');
      expect(
        Directionality.of(tester.element(find.byType(Form).first)),
        TextDirection.rtl,
      );
      expect(
        Theme.of(tester.element(find.byType(Form).first)).brightness,
        Brightness.dark,
      );
    },
  );

  testWidgets('leaving a dirty profile asks before discarding the draft', (
    tester,
  ) async {
    await pumpApp(
      tester,
      auth: FakeAuth(identity: const AuthIdentity('user-1', 'a@example.test')),
    );
    await tester.tap(find.text('Mon profil'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('edit-my-profile')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('profile-nickname')),
      'Draft name',
    );
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Quitter sans enregistrer ?'), findsOneWidget);
    await tester.tap(find.text('Continuer à modifier'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('profile-nickname')), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quitter'));
    await tester.pumpAndSettle();
    expect(find.text('Amira'), findsOneWidget);
  });

  testWidgets(
    'sign-out removes member screens while retaining device preferences',
    (tester) async {
      final harness = await pumpApp(
        tester,
        auth: FakeAuth(
          identity: const AuthIdentity('user-1', 'a@example.test'),
        ),
        preferences: {'rencontre.locale': 'en', 'rencontre.theme': 'dark'},
      );
      expect(find.text('Yasmine'), findsOneWidget);
      harness.auth.emit(null);
      await tester.pumpAndSettle();
      expect(find.text('Yasmine'), findsNothing);
      expect(find.text('Send me a code'), findsOneWidget);
      expect(harness.container.read(preferencesProvider).languageCode, 'en');
      expect(
        harness.container.read(preferencesProvider).themeMode,
        ThemeMode.dark,
      );
    },
  );

  testWidgets(
    'country and language picker selections reach discovery together',
    (tester) async {
      final harness = await pumpApp(
        tester,
        auth: FakeAuth(
          identity: const AuthIdentity('user-1', 'a@example.test'),
        ),
      );
      await tester.tap(find.text('Filtres'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pays d’origine'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Maroc');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(CheckboxListTile, 'Maroc'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Enregistrer'));
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Langues parlées'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Arabe');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(CheckboxListTile, 'Arabe'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Enregistrer'));
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Voir les profils'));
      await tester.tap(find.text('Voir les profils'));
      await tester.pumpAndSettle();
      expect(harness.members.calls.last['p_origin_country_codes'], ['MA']);
      expect(harness.members.calls.last['p_languages_spoken'], ['ar']);
    },
  );

  testWidgets(
    'foreground refresh keeps drafts and notices changed moderation',
    (tester) async {
      final harness = await pumpApp(
        tester,
        auth: FakeAuth(
          identity: const AuthIdentity('user-1', 'a@example.test'),
        ),
      );
      await tester.tap(find.text('Mon profil'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('edit-my-profile')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('profile-nickname')),
        'Draft on resume',
      );
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('profile-nickname')),
            )
            .controller!
            .text,
        'Draft on resume',
      );
      harness.members.profile = member(status: 'disabled');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text('Votre profil est désactivé'), findsOneWidget);
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('profile-nickname')),
            )
            .controller!
            .text,
        'Draft on resume',
      );
    },
  );

  testWidgets(
    'system theme follows the OS while an explicit choice overrides it',
    (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final harness = await pumpApp(tester);
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pumpAndSettle();
      expect(
        Theme.of(tester.element(find.byType(Form))).brightness,
        Brightness.dark,
      );
      await harness.container
          .read(preferencesProvider.notifier)
          .setTheme(ThemeMode.light);
      await tester.pumpAndSettle();
      expect(
        Theme.of(tester.element(find.byType(Form))).brightness,
        Brightness.light,
      );
    },
  );

  for (final locale in ['fr', 'en', 'ar']) {
    for (final mode in ['light', 'dark']) {
      testWidgets(
        '$locale login renders at large text in $mode mode on a narrow phone',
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
            preferences: {'rencontre.locale': locale, 'rencontre.theme': mode},
          );
          final context = tester.element(find.byType(Form));
          expect(
            Directionality.of(context),
            locale == 'ar' ? TextDirection.rtl : TextDirection.ltr,
          );
          expect(
            Theme.of(context).brightness,
            mode == 'dark' ? Brightness.dark : Brightness.light,
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
