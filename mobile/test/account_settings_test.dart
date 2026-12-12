import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:rencontre/app/router.dart';
import 'package:rencontre/app/providers.dart';
import 'package:rencontre/core/auth/auth_repository.dart';
import 'package:rencontre/core/network/api_client.dart';
import 'package:rencontre/core/network/app_failure.dart';
import 'package:rencontre/features/settings/account_controller.dart';
import 'package:rencontre/features/settings/account_repository.dart';
import 'test_support.dart';

void main() {
  Future<TestHarness> show(
    WidgetTester tester,
    FakeAccount account, {
    FakeExport? exporter,
    String locale = 'fr',
  }) async {
    final h = await pumpApp(
      tester,
      account: account,
      exporter: exporter,
      auth: FakeAuth(identity: const AuthIdentity('user-1', 'a@example.test')),
      preferences: {'rencontre.locale': locale},
    );
    h.container.read(routerProvider).go('/settings');
    await tester.pumpAndSettle();
    return h;
  }

  Future<void> tap(WidgetTester tester, String key) async {
    final finder = find.byKey(ValueKey(key));
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'privacy preferences persist independently and failure keeps server value',
    (tester) async {
      final repo = FakeAccount();
      await show(tester, repo);
      await tap(tester, 'online-visibility');
      expect(repo.writes.single['online'], false);
      expect(repo.writes.single['userId'], 'user-1');
      expect(
        tester
            .widget<SwitchListTile>(
              find.byKey(const ValueKey('online-visibility')),
            )
            .value,
        isFalse,
      );
      repo.failure = const AppFailure(FailureKind.network);
      await tap(tester, 'email-notifications');
      expect(
        tester
            .widget<SwitchListTile>(
              find.byKey(const ValueKey('email-notifications')),
            )
            .value,
        isTrue,
      );
      expect(repo.writes, hasLength(2));
    },
  );
  testWidgets('export shares returned JSON without ending session', (
    tester,
  ) async {
    final repo = FakeAccount();
    final files = FakeExport();
    final h = await show(tester, repo, exporter: files);
    await tap(tester, 'export-account');
    expect(repo.exports, 1);
    expect(files.shared.single['account'], {'id': 'user-1'});
    expect(h.auth.identity, isNotNull);
  });
  testWidgets('export single flight and logout discard late personal data', (
    tester,
  ) async {
    final repo = FakeAccount()..gate = Completer<void>();
    final files = FakeExport();
    final h = await show(tester, repo, exporter: files);
    final action = h.container.read(accountActionProvider.notifier);
    final pending = action.export(const Rect.fromLTWH(0, 0, 50, 50));
    expect(await action.export(const Rect.fromLTWH(0, 0, 50, 50)), isFalse);
    h.auth.emit(null);
    await tester.pumpAndSettle();
    repo.gate!.complete();
    await pending;
    await tester.pumpAndSettle();
    expect(repo.exports, 1);
    expect(files.shared, isEmpty);
  });
  testWidgets(
    'deletion cancel never sends; failure retains signed-in session',
    (tester) async {
      final repo = FakeAccount()
        ..failure = const AppFailure(FailureKind.network);
      final h = await show(tester, repo);
      await tap(tester, 'delete-account');
      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();
      expect(repo.deletions, 0);
      await tap(tester, 'delete-account');
      await tap(tester, 'confirm-delete-account');
      expect(repo.deletions, 1);
      expect(h.auth.identity, isNotNull);
      expect(h.container.read(authStateProvider).value?.id, 'user-1');
      expect(
        h.container.read(accountActionProvider).error?.kind,
        FailureKind.network,
      );
    },
  );
  testWidgets('confirmed deletion clears session and export cache', (
    tester,
  ) async {
    final repo = FakeAccount();
    final files = FakeExport();
    final h = await show(tester, repo, exporter: files);
    await tap(tester, 'delete-account');
    await tap(tester, 'confirm-delete-account');
    expect(repo.deletions, 1);
    expect(h.auth.identity, isNull);
    expect(files.clears, greaterThan(0));
    expect(find.byKey(const ValueKey('delete-account')), findsNothing);
  });
  for (final locale in ['fr', 'en', 'ar']) {
    testWidgets('$locale account controls fit narrow screens with large text', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await show(tester, FakeAccount(), locale: locale);
      await tap(tester, 'delete-account');
      expect(
        find.byKey(const ValueKey('confirm-delete-account')).hitTestable(),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }
  test(
    'repository allowlists preferences and GDPR commands carry no user-supplied ID',
    () async {
      final requests = <http.Request>[];
      var deleteSuccess = true;
      final transport = MockClient((r) async {
        requests.add(r);
        final body = r.url.path.endsWith('/gdpr/export')
            ? {
                'exportedAt': '2026-12-12',
                'account': {'id': 'user-1'},
              }
            : r.url.path.endsWith('/gdpr/delete')
            ? {'success': deleteSuccess}
            : r.method == 'PATCH'
            ? {'user_id': 'user-1'}
            : {
                'show_online_status': false,
                'email_new_message_notifications': true,
                'email_new_message_cooldown_minutes': 30,
              };
        return http.Response(
          jsonEncode(body),
          200,
          headers: {'content-type': 'application/json'},
          request: r,
        );
      });
      final client = SupabaseClient(
        'https://example.supabase.co',
        'public-key',
        httpClient: transport,
      );
      addTearDown(client.dispose);
      final repo = SupabaseAccountRepository(
        client,
        ApiClient(
          baseUrl: 'https://api.example.test',
          token: () async => 'test-token',
          httpClient: transport,
        ),
      );
      expect((await repo.settings('user-1')).online, isFalse);
      await repo.save('user-1', email: false, cooldown: 30);
      expect(jsonDecode(requests.last.body), {
        'email_new_message_notifications': false,
        'email_new_message_cooldown_minutes': 30,
      });
      expect(requests.last.url.queryParameters['user_id'], 'eq.user-1');
      await repo.export();
      expect(jsonDecode(requests.last.body), {});
      await repo.delete();
      expect(jsonDecode(requests.last.body), {});
      expect(requests.last.headers['Authorization'], 'Bearer test-token');
      deleteSuccess = false;
      await expectLater(repo.delete(), throwsA(isA<AppFailure>()));
    },
  );
}
