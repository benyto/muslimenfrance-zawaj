import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rencontre/app/preferences/app_preferences.dart';
import 'package:rencontre/app/preferences/preferences_controller.dart';
import 'package:rencontre/app/preferences/preferences_repository.dart';
import 'package:rencontre/app/router.dart';
import 'package:rencontre/core/auth/auth_repository.dart';
import 'package:rencontre/features/discovery/discovery_controller.dart';
import 'package:rencontre/features/profiles/profile_models.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'test_support.dart';

void main() {
  test('unknown or missing stored layouts use cards', () async {
    SharedPreferences.setMockInitialValues({
      'rencontre.profile-list-layout': 'unknown',
    });
    final repository = PreferencesRepository(
      await SharedPreferences.getInstance(),
    );
    expect(repository.load().profileListLayout, ProfileListLayout.cards);
  });
  test(
    'display choice survives restart and subsequent locale and theme changes',
    () async {
      SharedPreferences.setMockInitialValues({});
      final repository = PreferencesRepository(
        await SharedPreferences.getInstance(),
      );
      final container = ProviderContainer(
        overrides: [
          preferencesRepositoryProvider.overrideWithValue(repository),
        ],
      );
      final controller = container.read(preferencesProvider.notifier);
      await Future.wait([
        controller.setProfileListLayout(ProfileListLayout.rows),
        controller.setLanguage('ar'),
        controller.setTheme(ThemeMode.dark),
      ]);
      container.dispose();
      final restored = ProviderContainer(
        overrides: [
          preferencesRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(restored.dispose);
      expect(
        restored.read(preferencesProvider).profileListLayout,
        ProfileListLayout.rows,
      );
      expect(restored.read(preferencesProvider).languageCode, 'ar');
      expect(restored.read(preferencesProvider).themeMode, ThemeMode.dark);
    },
  );
  testWidgets(
    'switching layout retains loaded results, filters and member navigation',
    (tester) async {
      final harness = await pumpApp(
        tester,
        auth: FakeAuth(
          identity: const AuthIdentity('user-1', 'a@example.test'),
        ),
      );
      harness.container
          .read(discoveryFilterProvider.notifier)
          .update(const DiscoveryFilter(origins: ['MA'], languages: ['ar']));
      await tester.pumpAndSettle();
      final calls = harness.members.calls.length;
      await tester.tap(find.byTooltip('Liste'));
      await tester.pumpAndSettle();
      final row = find.byKey(const ValueKey('profile-row-member-2'));
      expect(row, findsOneWidget);
      expect(find.byKey(const ValueKey('profile-card-member-2')), findsNothing);
      expect(harness.members.calls.length, calls);
      expect(harness.container.read(discoveryFilterProvider).origins, ['MA']);
      expect(harness.container.read(discoveryFilterProvider).languages, ['ar']);
      await tester.scrollUntilVisible(
        row,
        150,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView).first,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(find.text('Profil du membre'), findsOneWidget);
      harness.container.read(routerProvider).pop();
      await tester.pumpAndSettle();
      expect(row, findsOneWidget);
      final cards = find.byTooltip('Cartes');
      await tester.ensureVisible(cards);
      await tester.tap(cards);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('profile-card-member-2')),
        findsOneWidget,
      );
      expect(harness.members.calls.length, calls);
    },
  );
  for (final locale in ['fr', 'en', 'ar']) {
    for (final mode in ['light', 'dark']) {
      testWidgets('$locale rows support large text in $mode mode', (
        tester,
      ) async {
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
          preferences: {
            'rencontre.locale': locale,
            'rencontre.theme': mode,
            'rencontre.profile-list-layout': 'rows',
          },
        );
        final row = find.byKey(const ValueKey('profile-row-member-2'));
        await tester.scrollUntilVisible(
          row,
          150,
          scrollable: find
              .descendant(
                of: find.byType(CustomScrollView).first,
                matching: find.byType(Scrollable),
              )
              .first,
        );
        expect(
          Directionality.of(tester.element(row)),
          locale == 'ar' ? TextDirection.rtl : TextDirection.ltr,
        );
        expect(
          Theme.of(tester.element(row)).brightness,
          mode == 'dark' ? Brightness.dark : Brightness.light,
        );
        expect(tester.takeException(), null);
      });
    }
  }
}
