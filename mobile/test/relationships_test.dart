import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:rencontre/app/router.dart';
import 'package:rencontre/core/auth/auth_repository.dart';
import 'package:rencontre/core/network/api_client.dart';
import 'package:rencontre/core/network/app_failure.dart';
import 'package:rencontre/features/relationships/relationship_controller.dart';
import 'package:rencontre/features/relationships/relationship_repository.dart';
import 'test_support.dart';
import 'package:rencontre/features/profiles/profile_detail_screen.dart';
import 'package:rencontre/features/messaging/message_models.dart';

void main() {
  Future<TestHarness> show(
    WidgetTester tester,
    FakeRelationships repo, {
    String route = '/profile/member-2',
  }) async {
    final h = await pumpApp(
      tester,
      auth: FakeAuth(identity: const AuthIdentity('user-1', 'a@example.com')),
      relationships: repo,
    );
    h.container.read(routerProvider).go(route);
    await tester.pumpAndSettle();
    return h;
  }

  Future<void> menu(WidgetTester tester, String label) async {
    await tester.tap(find.byKey(const ValueKey('profile-actions')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  testWidgets('favorites persist and appear in saved profiles', (tester) async {
    final repo = FakeRelationships();
    final h = await show(tester, repo);
    await tester.tap(find.byKey(const ValueKey('toggle-favorite')));
    await tester.pumpAndSettle();
    expect(repo.writes.single, ('favorite', 'profile-1', 'member-2', true));
    expect(find.byTooltip('Retirer des favoris'), findsOneWidget);
    h.container.read(routerProvider).go('/favorites');
    await tester.pumpAndSettle();
    expect(find.text('Yasmine'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('toggle-favorite')));
    await tester.pumpAndSettle();
    expect(find.text('Aucun favori pour le moment.'), findsOneWidget);
  });
  testWidgets('favorites reuse discovery cards and persisted row layout', (
    tester,
  ) async {
    final repo = FakeRelationships()
      ..saved = [const SavedProfile('member-2', 'Yasmine')];
    final h = await show(tester, repo, route: '/favorites');
    expect(find.byKey(const ValueKey('profile-card-member-2')), findsOneWidget);
    expect(find.byKey(const ValueKey('profile-layout-switch')), findsOneWidget);
    await tester.tap(find.byIcon(Icons.view_list_rounded));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('profile-row-member-2')), findsOneWidget);
    expect(find.byIcon(Icons.person_outline), findsWidgets);
    h.container.read(routerProvider).go('/discover');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('profile-row-member-2')), findsOneWidget);
    h.container.read(routerProvider).go('/favorites');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('profile-row-member-2')), findsOneWidget);
    await tester.tap(find.text('Yasmine'));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileDetailScreen), findsOneWidget);
  });
  testWidgets('ignore explains direction, confirms, and can be undone', (
    tester,
  ) async {
    final repo = FakeRelationships();
    final h = await show(tester, repo);
    await menu(tester, 'Ignorer');
    expect(
      find.textContaining('pourra toujours voir votre profil'),
      findsOneWidget,
    );
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(repo.writes, isEmpty);
    await menu(tester, 'Ignorer');
    await tester.tap(find.widgetWithText(FilledButton, 'Ignorer'));
    await tester.pumpAndSettle();
    expect(repo.writes.single, ('ignore', 'profile-1', 'member-2', true));
    h.container.read(routerProvider).go('/ignored');
    await tester.pumpAndSettle();
    await menu(tester, 'Ne plus ignorer');
    await tester.tap(find.widgetWithText(FilledButton, 'Ne plus ignorer'));
    await tester.pumpAndSettle();
    expect(repo.hidden, isEmpty);
    expect(find.text('Aucun profil ignoré.'), findsOneWidget);
  });
  testWidgets('report sends profile target and preserves draft on failure', (
    tester,
  ) async {
    final repo = FakeRelationships()
      ..failure = const AppFailure(FailureKind.reportAlreadySent);
    await show(tester, repo);
    await menu(tester, 'Signaler ce profil');
    await tester.enterText(
      find.byKey(const ValueKey('report-description')),
      'Un problème',
    );
    await tester.tap(find.byKey(const ValueKey('submit-report')));
    await tester.pumpAndSettle();
    expect(repo.reports.single, ('profile', 'member-2', 'spam', 'Un problème'));
    expect(find.text('Un problème'), findsOneWidget);
    expect(find.textContaining('déjà été signalé'), findsOneWidget);
    repo.failure = null;
    await tester.tap(find.byKey(const ValueKey('submit-report')));
    await tester.pumpAndSettle();
    expect(find.text('Signalement reçu. Merci.'), findsOneWidget);
  });
  testWidgets('failed favorite stays unsaved and allows manual retry', (
    tester,
  ) async {
    final repo = FakeRelationships()
      ..failure = const AppFailure(FailureKind.network);
    await show(tester, repo);
    await tester.tap(find.byKey(const ValueKey('toggle-favorite')));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Ajouter aux favoris'), findsOneWidget);
    expect(repo.writes, hasLength(1));
    repo.failure = null;
    await tester.tap(find.byKey(const ValueKey('toggle-favorite')));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Retirer des favoris'), findsOneWidget);
  });
  testWidgets('self actions cannot write', (tester) async {
    final repo = FakeRelationships();
    final h = await show(tester, repo);
    final sub = h.container.listen(
      relationshipActionProvider('profile-1'),
      (_, _) {},
    );
    expect(
      await h.container
          .read(relationshipActionProvider('profile-1').notifier)
          .set(ignored: true, value: true),
      isFalse,
    );
    expect(repo.writes, isEmpty);
    sub.close();
  });
  testWidgets('received message long press reports the message ID', (
    tester,
  ) async {
    final repo = FakeRelationships();
    final messages = FakeMessaging()
      ..conversationId = 'conversation-1'
      ..history = [
        ChatMessage(
          id: 'message-9',
          conversationId: 'conversation-1',
          senderId: 'member-2',
          recipientId: 'profile-1',
          content: 'Message to report',
          createdAt: DateTime.utc(2026, 12, 12),
        ),
      ];
    addTearDown(messages.close);
    final h = await pumpApp(
      tester,
      auth: FakeAuth(identity: const AuthIdentity('user-1', 'a@example.test')),
      relationships: repo,
      messaging: messages,
    );
    h.container.read(routerProvider).go('/messages/member-2');
    await tester.pumpAndSettle();
    await tester.longPress(find.text('Message to report'));
    await tester.pumpAndSettle();
    expect(find.text('Signaler ce message'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('submit-report')));
    await tester.pumpAndSettle();
    expect(repo.reports.single.$1, 'message');
    expect(repo.reports.single.$2, 'message-9');
  });
  for (final locale in ['fr', 'en', 'ar']) {
    testWidgets('$locale report dialog supports narrow screen and large text', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final h = await pumpApp(
        tester,
        auth: FakeAuth(
          identity: const AuthIdentity('user-1', 'a@example.test'),
        ),
        relationships: FakeRelationships(),
        preferences: {'rencontre.locale': locale},
      );
      h.container.read(routerProvider).go('/profile/member-2');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('profile-actions')));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.flag_outlined));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('submit-report')).hitTestable(),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }
  test('repository scopes writes and uses authenticated report API', () async {
    final requests = <http.Request>[];
    final transport = MockClient((r) async {
      requests.add(r);
      return http.Response(
        r.url.path.contains('/rpc/') ? '[]' : '{}',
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
    final repo = SupabaseRelationshipRepository(
      client,
      ApiClient(
        baseUrl: 'https://api.example.test',
        token: () async => 'test-token',
        httpClient: transport,
      ),
    );
    await repo.favorites();
    await repo.ignored();
    await repo.favorite('own-profile', 'peer-profile', true);
    await repo.ignore('own-profile', 'peer-profile', false);
    await repo.report('message', 'message-id', 'harassment', '  details  ');
    expect(requests[0].url.path, '/rest/v1/rpc/get_my_favorites');
    expect(jsonDecode(requests[2].body), {
      'profile_id': 'own-profile',
      'favorited_profile_id': 'peer-profile',
    });
    expect(requests[3].url.queryParameters, {
      'ignorer_profile_id': 'eq.own-profile',
      'ignored_profile_id': 'eq.peer-profile',
    });
    expect(requests.last.headers['Authorization'], 'Bearer test-token');
    expect(jsonDecode(requests.last.body), {
      'contentType': 'message',
      'contentId': 'message-id',
      'reason': 'harassment',
      'description': 'details',
    });
  });
  test(
    'report-specific errors do not become photo validation errors',
    () async {
      for (final (code, kind) in [
        (400, FailureKind.invalidReport),
        (409, FailureKind.reportAlreadySent),
        (429, FailureKind.rateLimit),
      ]) {
        final transport = MockClient((_) async => http.Response('{}', code));
        final api = ApiClient(
          baseUrl: 'https://api.example.test',
          token: () async => 'token',
          httpClient: transport,
        );
        await expectLater(
          api.post('/reports', {}),
          throwsA(isA<AppFailure>().having((e) => e.kind, 'kind', kind)),
        );
        transport.close();
      }
    },
  );
}
