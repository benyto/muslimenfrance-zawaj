import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rencontre/app/l10n/generated/app_localizations.dart';
import 'package:rencontre/app/preferences/preferences_controller.dart';
import 'package:rencontre/core/auth/auth_repository.dart';
import 'package:rencontre/core/widgets/origin_flags.dart';
import 'package:rencontre/features/profiles/profile_models.dart';
import 'test_support.dart';

void main() {
  test(
    'discovery consumes optional origin arrays without breaking older servers',
    () {
      final row = {'id': 'p', 'nickname': 'A', 'age': 25};
      expect(DiscoveryProfile.fromJson(row).origins, isEmpty);
      expect(
        DiscoveryProfile.fromJson({
          ...row,
          'origin_country_codes': ['FR', 'MA'],
        }).origins,
        ['FR', 'MA'],
      );
      expect(
        DiscoveryProfile.fromJson({
          ...row,
          'origin_country_code': 'MA',
        }).origins,
        ['MA'],
      );
      expect(
        DiscoveryProfile.fromJson({
          ...row,
          'origin_country_codes': <String>[],
          'origin_country_code': 'MA',
        }).origins,
        isEmpty,
      );
      expect(
        ProfileDetail.fromJson({...row, 'origin_country_code': 'FR'}).origins,
        ['FR'],
      );
      expect(countryFlag('FR'), '🇫🇷');
      expect(countryFlag('MA'), '🇲🇦');
    },
  );
  testWidgets('cards, rows and details show origin flags beside aliases', (
    tester,
  ) async {
    final harness = await pumpApp(
      tester,
      auth: FakeAuth(identity: const AuthIdentity('user-1', 'a@example.test')),
    );
    expect(find.text('🇫🇷'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(ProfileAlias),
        matching: find.text('🇫🇷'),
      ),
      findsOneWidget,
    );
    expect(find.text('🇲🇦'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('Pays d’origine: France, Maroc')),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Liste'));
    await tester.pumpAndSettle();
    expect(find.text('🇫🇷'), findsOneWidget);
    expect(find.text('🇲🇦'), findsOneWidget);
    expect(find.text('+1'), findsNothing);
    final row = find.byKey(const ValueKey('profile-row-member-2'));
    await tester.ensureVisible(row);
    await tester.tap(row);
    await tester.pumpAndSettle();
    // Profiles without visible photos still show their origin badge.
    expect(find.text('🇲🇦'), findsOneWidget);
    expect(find.text('Maroc'), findsOneWidget);
    await harness.container
        .read(preferencesProvider.notifier)
        .setLanguage('ar');
    await tester.pumpAndSettle();
    expect(find.text('المغرب'), findsOneWidget);
  });
  testWidgets(
    'badges normalize and deduplicate countries and ignore unknown codes',
    (tester) async {
      final harness = await pumpApp(tester);
      // Reuse the app's localized provider scope with a deliberately narrow badge.
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: harness.container,
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('fr'),
            home: const Scaffold(
              body: Center(
                child: SizedBox(
                  width: 76,
                  height: 96,
                  child: PhotoWithOrigins(
                    origins: [' fr ', 'FR', 'MA', 'DZ', 'TN', 'ZZ', 'BAD'],
                    compact: true,
                    child: ColoredBox(color: Colors.blue),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('🇫🇷'), findsOneWidget);
      expect(find.text('🇲🇦'), findsOneWidget);
      expect(find.text('+3'), findsNothing);
      expect(
        find.bySemanticsLabel(
          'Pays d’origine: France, Maroc, Algérie, Tunisie',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), null);
    },
  );
}
