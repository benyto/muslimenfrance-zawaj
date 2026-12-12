import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:rencontre/app/providers.dart';
import 'package:rencontre/app/router.dart';
import 'package:rencontre/core/auth/auth_repository.dart';
import 'package:rencontre/core/network/api_client.dart';
import 'package:rencontre/core/network/app_failure.dart';
import 'package:rencontre/features/messaging/message_models.dart';
import 'package:rencontre/features/messaging/messaging_controller.dart';
import 'package:rencontre/features/messaging/messaging_repository.dart';
import 'package:rencontre/features/profiles/profile_models.dart';
import 'package:rencontre/features/profiles/profile_detail_screen.dart';
import 'test_support.dart';

ChatMessage incoming(int index, {bool mine = false, DateTime? at}) =>
    ChatMessage(
      id: index.toString().padLeft(3, '0'),
      conversationId: 'conversation-1',
      senderId: mine ? 'profile-1' : 'member-2',
      recipientId: mine ? 'member-2' : 'profile-1',
      content: 'Message $index',
      createdAt: at ?? DateTime.utc(2026, 12, 6, 10, index),
    );
const summary = ConversationSummary(
  id: 'conversation-1',
  peerId: 'member-2',
  nickname: 'Yasmine',
  lastContent: 'Bonjour',
  unread: 2,
);
Future<TestHarness> showChat(
  WidgetTester tester,
  FakeMessaging repo, {
  String locale = 'fr',
  String mode = 'light',
}) async {
  addTearDown(repo.close);
  final harness = await pumpApp(
    tester,
    messaging: repo,
    auth: FakeAuth(identity: const AuthIdentity('user-1', 'a@example.test')),
    preferences: {'rencontre.locale': locale, 'rencontre.theme': mode},
  );
  harness.container.read(routerProvider).go('/messages/member-2');
  await tester.pumpAndSettle();
  return harness;
}

void main() {
  test(
    'merge orders equal timestamps by id, deduplicates, and never regresses a read receipt',
    () {
      final at = DateTime.utc(2026, 12, 6);
      final a = incoming(1, at: at), b = incoming(2, at: at);
      final rows = mergeMessages([a.read(), b], [a, b]);
      expect(rows.map((m) => m.id), ['002', '001']);
      expect(rows.last.isRead, true);
    },
  );
  test(
    'message API sends only recipient/content with current bearer and maps errors without retry',
    () async {
      final requests = <http.Request>[];
      var status = 200;
      final body = {
        'id': 'message-1',
        'conversation_id': 'conversation-1',
        'sender_profile_id': 'profile-1',
        'recipient_profile_id': 'member-2',
        'content': 'Hello',
        'is_read': false,
        'created_at': '2026-12-06T10:00:00Z',
      };
      final api = ApiClient(
        baseUrl: 'https://api.example',
        token: () async => 'current-token',
        httpClient: MockClient((request) async {
          requests.add(request);
          return http.Response(jsonEncode(body), status);
        }),
      );
      final client = SupabaseClient(
        'https://project.supabase.co',
        'publishable',
      );
      addTearDown(client.dispose);
      final repo = SupabaseMessagingRepository(client, api);
      final message = await repo.send('member-2', '  Hello  ');
      expect(message.content, 'Hello');
      expect(requests.single.url.path, '/messages');
      expect(requests.single.headers['Authorization'], 'Bearer current-token');
      expect(jsonDecode(requests.single.body), {
        'recipientProfileId': 'member-2',
        'content': 'Hello',
      });
      for (final (code, kind) in [
        (402, FailureKind.subscriptionRequired),
        (403, FailureKind.messagingForbidden),
        (404, FailureKind.notFound),
        (400, FailureKind.invalidMessage),
        (429, FailureKind.rateLimit),
      ]) {
        status = code;
        await expectLater(
          repo.send('member-2', 'Hello'),
          throwsA(isA<AppFailure>().having((e) => e.kind, 'kind', kind)),
        );
      }
      expect(requests.length, 6);
      await expectLater(repo.send('member-2', ' '), throwsA(isA<AppFailure>()));
      await expectLater(
        repo.send('member-2', 'x' * 1001),
        throwsA(isA<AppFailure>()),
      );
      expect(requests.length, 6);
    },
  );
  test(
    'history uses a bounded tuple cursor and read updates target only received, visible IDs',
    () async {
      final requests = <http.Request>[];
      final client = SupabaseClient(
        'https://project.supabase.co',
        'publishable',
        httpClient: MockClient((request) async {
          requests.add(request);
          return http.Response(
            request.method == 'GET' ? '[]' : '',
            200,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }),
      );
      addTearDown(client.dispose);
      final repo = SupabaseMessagingRepository(
        client,
        ApiClient(
          baseUrl: 'https://api.example',
          token: () async => 'token',
          httpClient: MockClient((_) async => http.Response('{}', 200)),
        ),
      );
      final cursor = ChatMessage(
        id: 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
        conversationId: 'conversation-1',
        senderId: 'member-2',
        recipientId: 'profile-1',
        content: 'cursor',
        createdAt: DateTime.utc(2026, 12, 6, 10, 0, 0, 123, 456),
      );
      await repo.messages('conversation-1', before: cursor);
      expect(requests.single.url.queryParameters['limit'], '30');
      expect(
        requests.single.url.queryParameters['order'],
        'created_at.desc.nullslast,id.desc.nullslast',
      );
      expect(
        requests.single.url.queryParameters['or'],
        contains(
          'created_at.eq.2026-12-06T10:00:00.123456Z,id.lt.${cursor.id}',
        ),
      );
      await repo.markRead('conversation-1', 'profile-1', ['message-1']);
      expect(requests.last.method, 'PATCH');
      expect(jsonDecode(requests.last.body), {'is_read': true});
      expect(
        requests.last.url.queryParameters['recipient_profile_id'],
        'eq.profile-1',
      );
      expect(
        requests.last.url.queryParameters['conversation_id'],
        'eq.conversation-1',
      );
      expect(requests.last.url.queryParameters['id'], 'in.("message-1")');
      expect(requests.last.url.queryParameters['is_read'], 'eq.false');
    },
  );
  testWidgets(
    'inbox shows unread counts, opens a conversation and hides navigation inside chat',
    (tester) async {
      final repo = FakeMessaging()
        ..inbox = [summary]
        ..conversationId = 'conversation-1'
        ..history = [incoming(1)];
      addTearDown(repo.close);
      final harness = await pumpApp(
        tester,
        messaging: repo,
        auth: FakeAuth(
          identity: const AuthIdentity('user-1', 'a@example.test'),
        ),
      );
      harness.container.read(routerProvider).go('/messages');
      await tester.pumpAndSettle();
      expect(find.text('Bonjour'), findsOneWidget);
      expect(find.byType(Badge), findsWidgets);
      await tester.tap(
        find.byKey(const ValueKey('conversation-conversation-1')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Message 1'), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(repo.readIds, ['001']);
      harness.container.read(routerProvider).pop();
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsOneWidget);
    },
  );
  for (final target in ['chat-peer-profile', 'chat-peer-profile-icon']) {
    testWidgets(
      'inbox to chat to peer profile through $target does not duplicate navigators',
      (tester) async {
        final repo = FakeMessaging()
          ..inbox = [summary]
          ..conversationId = 'conversation-1';
        addTearDown(repo.close);
        final harness = await pumpApp(
          tester,
          messaging: repo,
          auth: FakeAuth(
            identity: const AuthIdentity('user-1', 'a@example.test'),
          ),
        );
        harness.container.read(routerProvider).go('/messages');
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('conversation-conversation-1')),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('message-draft')),
          'Keep my draft',
        );
        await tester.pump();
        await tester.tap(find.byKey(ValueKey(target)));
        await tester.pumpAndSettle();
        expect(tester.takeException(), null);
        expect(find.byType(ProfileDetailScreen), findsOneWidget);
        harness.container.read(routerProvider).pop();
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<TextField>(find.byKey(const ValueKey('message-draft')))
              .controller!
              .text,
          'Keep my draft',
        );
      },
    );
  }
  testWidgets(
    'tapping the chat header opens the peer profile and back preserves the draft',
    (tester) async {
      final harness = await showChat(tester, FakeMessaging());
      await tester.enterText(
        find.byKey(const ValueKey('message-draft')),
        'Keep my draft',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('chat-peer-profile')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ProfileDetailScreen>(find.byType(ProfileDetailScreen))
            .profileId,
        'member-2',
      );
      expect(find.text('Profil du membre'), findsOneWidget);
      harness.container.read(routerProvider).pop();
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('message-draft')))
            .controller!
            .text,
        'Keep my draft',
      );
    },
  );
  testWidgets(
    'empty conversation sends once, resolves server conversation, and deduplicates realtime echo',
    (tester) async {
      final repo = FakeMessaging();
      final harness = await showChat(tester, repo);
      expect(
        find.text('Commencez la conversation avec un premier message.'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<IconButton>(find.byKey(const ValueKey('send-message')))
            .onPressed,
        null,
      );
      await tester.enterText(
        find.byKey(const ValueKey('message-draft')),
        '  Hello  ',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('send-message')));
      await tester.pumpAndSettle();
      expect(repo.sent, ['Hello']);
      expect(find.text('Hello'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('message-draft')))
            .controller!
            .text,
        '',
      );
      expect(
        harness.container.read(threadProvider('member-2')).conversationId,
        'conversation-1',
      );
      repo.threadChanges.add(MessageChange(message: repo.history.single));
      await tester.pumpAndSettle();
      expect(
        harness.container.read(threadProvider('member-2')).messages.length,
        1,
      );
      expect(repo.readIds, isEmpty);
    },
  );
  testWidgets(
    'first incoming message appears while an empty chat is already open',
    (tester) async {
      final repo = FakeMessaging();
      await showChat(tester, repo);
      repo.conversationId = 'conversation-1';
      repo.history = [incoming(1)];
      repo.inboxChanges.add(MessageChange(message: repo.history.single));
      await tester.pumpAndSettle();
      expect(find.text('Message 1'), findsOneWidget);
    },
  );
  testWidgets(
    'subscription failure keeps the draft and never automatically retries sending',
    (tester) async {
      final repo = FakeMessaging()
        ..sendError = const AppFailure(FailureKind.subscriptionRequired);
      await showChat(tester, repo);
      await tester.enterText(
        find.byKey(const ValueKey('message-draft')),
        'Keep this draft',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('send-message')));
      await tester.pumpAndSettle();
      expect(
        find.text('Un abonnement actif est requis pour envoyer des messages.'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('message-draft')))
            .controller!
            .text,
        'Keep this draft',
      );
      expect(repo.sendAttempts, 1);
    },
  );
  testWidgets(
    'sending disables duplicate submission and survives profile refresh without another write',
    (tester) async {
      final repo = FakeMessaging()..sendGate = Completer<void>();
      final harness = await showChat(tester, repo);
      await tester.enterText(
        find.byKey(const ValueKey('message-draft')),
        'One message',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('send-message')));
      await tester.pump();
      expect(find.byKey(const ValueKey('send-message')), findsNothing);
      harness.container.invalidate(myProfileProvider);
      await tester.pump();
      await tester.pump();
      final controller = harness.container.read(
        threadProvider('member-2').notifier,
      );
      expect(await controller.send('One message'), false);
      repo.sendGate!.complete();
      await tester.pumpAndSettle();
      expect(repo.sendAttempts, 1);
      expect(find.text('One message'), findsOneWidget);
    },
  );
  testWidgets(
    'pagination preserves equal-timestamp messages and realtime inserts stay newest',
    (tester) async {
      final at = DateTime.utc(2026, 12, 6);
      final repo = FakeMessaging()
        ..conversationId = 'conversation-1'
        ..history = List.generate(35, (i) => incoming(i, at: at));
      final harness = await showChat(tester, repo);
      final controller = harness.container.read(
        threadProvider('member-2').notifier,
      );
      await controller.loadMore();
      await tester.pumpAndSettle();
      expect(
        harness.container.read(threadProvider('member-2')).messages.length,
        35,
      );
      expect(repo.cursors.whereType<ChatMessage>().single.id, '005');
      repo.threadChanges.add(MessageChange(message: incoming(36)));
      await tester.pumpAndSettle();
      final state = harness.container.read(threadProvider('member-2'));
      expect(state.messages.first.id, '036');
      expect(state.messages.length, 36);
      expect(state.hasMore, false);
    },
  );
  testWidgets(
    'reconnect reloads latest history without skipping the missing interval',
    (tester) async {
      final repo = FakeMessaging()
        ..conversationId = 'conversation-1'
        ..history = [incoming(0)];
      final harness = await showChat(tester, repo);
      repo.history = List.generate(65, (i) => incoming(i));
      repo.threadChanges.add(const MessageChange(resync: true));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      final controller = harness.container.read(
        threadProvider('member-2').notifier,
      );
      await controller.loadMore();
      await controller.loadMore();
      await tester.pumpAndSettle();
      final state = harness.container.read(threadProvider('member-2'));
      expect(state.messages.length, 65);
      expect(state.messages.first.id, '064');
      expect(state.messages.last.id, '000');
    },
  );
  testWidgets('only messages visible in the foreground chat are marked read', (
    tester,
  ) async {
    final repo = FakeMessaging()
      ..conversationId = 'conversation-1'
      ..history = List.generate(30, incoming);
    final harness = await showChat(tester, repo);
    expect(repo.readIds, isNotEmpty);
    expect(repo.readIds.contains('000'), false);
    expect(repo.readIds.length, lessThan(30));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    final readCount = repo.readIds.length;
    final next = incoming(31);
    repo.history.add(next);
    repo.threadChanges.add(MessageChange(message: next));
    await tester.pumpAndSettle();
    expect(repo.readIds.length, readCount);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(
      harness.container.read(threadProvider('member-2')).messages.first.id,
      '031',
    );
    expect(repo.readIds, contains('031'));
  });
  testWidgets(
    'a lost send response keeps its draft and warning without retrying the write',
    (tester) async {
      final repo = FakeMessaging()
        ..sendError = TimeoutException('lost response');
      await showChat(tester, repo);
      await tester.enterText(
        find.byKey(const ValueKey('message-draft')),
        'Check before retry',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('send-message')));
      await tester.pumpAndSettle();
      expect(repo.sendAttempts, 1);
      expect(find.textContaining('vérifiez la conversation'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('message-draft')))
            .controller!
            .text,
        'Check before retry',
      );
    },
  );
  testWidgets(
    'new messages do not mark themselves read while reviewing older history',
    (tester) async {
      final repo = FakeMessaging()
        ..conversationId = 'conversation-1'
        ..history = List.generate(30, incoming);
      await showChat(tester, repo);
      final scroll = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byKey(const ValueKey('chat-messages')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      scroll.position.jumpTo(600);
      await tester.pumpAndSettle();
      final next = incoming(31);
      repo.history.add(next);
      repo.threadChanges.add(MessageChange(message: next));
      await tester.pumpAndSettle();
      expect(repo.readIds, isNot(contains('031')));
      expect(scroll.position.pixels, greaterThan(80));
    },
  );
  testWidgets(
    'switching accounts clears the draft and discards a late send response',
    (tester) async {
      final repo = FakeMessaging()..sendGate = Completer<void>();
      final harness = await showChat(tester, repo);
      await tester.enterText(
        find.byKey(const ValueKey('message-draft')),
        'Old account secret',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('send-message')));
      await tester.pump();
      harness.members.profile = MemberProfile(
        id: 'profile-2',
        userId: 'user-2',
        nickname: 'New account',
        gender: 'male',
        birthdate: DateTime(1990),
        status: 'approved',
        origins: [],
        languages: [],
      );
      harness.auth.emit(const AuthIdentity('user-2', 'other@example.test'));
      await tester.pumpAndSettle();
      repo.sendGate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Old account secret'), findsNothing);
      expect(
        harness.container.read(threadProvider('member-2')).messages,
        isEmpty,
      );
    },
  );
  testWidgets('logout clears the thread and late responses cannot restore it', (
    tester,
  ) async {
    final repo = FakeMessaging()..sendGate = Completer<void>();
    final harness = await showChat(tester, repo);
    await tester.enterText(
      find.byKey(const ValueKey('message-draft')),
      'Private draft',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('send-message')));
    await tester.pump();
    harness.auth.emit(null);
    await tester.pumpAndSettle();
    repo.sendGate!.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('message-draft')), findsNothing);
    expect(find.text('Private draft'), findsNothing);
    expect(find.text('Adresse email'), findsOneWidget);
  });
  testWidgets('pending profiles cannot open messaging', (tester) async {
    final repo = FakeMessaging();
    addTearDown(repo.close);
    final harness = await pumpApp(
      tester,
      messaging: repo,
      members: FakeMembers()..profile = member(status: 'pending'),
      auth: FakeAuth(identity: const AuthIdentity('user-1', 'a@example.test')),
    );
    harness.container.read(routerProvider).go('/messages/member-2');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('message-draft')), findsNothing);
    expect(repo.subscriptions, 0);
  });
  for (final locale in ['fr', 'en', 'ar']) {
    for (final mode in ['light', 'dark']) {
      testWidgets('$locale chat supports large text, keyboard and $mode mode', (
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
        final repo = FakeMessaging()
          ..conversationId = 'conversation-1'
          ..history = [incoming(1), incoming(2, mine: true)];
        await showChat(tester, repo, locale: locale, mode: mode);
        tester.view.viewInsets = const FakeViewPadding(bottom: 220);
        await tester.tap(find.byKey(const ValueKey('message-draft')));
        await tester.enterText(
          find.byKey(const ValueKey('message-draft')),
          'Hello مرحبا',
        );
        await tester.pump();
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('send-message')).hitTestable(),
          findsOneWidget,
        );
        expect(tester.takeException(), null);
      });
    }
  }
}
