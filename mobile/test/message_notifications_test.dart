import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rencontre/app/router.dart';
import 'package:rencontre/core/auth/auth_repository.dart';
import 'package:rencontre/features/messaging/message_models.dart';
import 'test_support.dart';

const summary = ConversationSummary(
  id: 'conversation-1',
  peerId: 'member-2',
  nickname: 'Yasmine',
  unread: 2,
  messageCount: 2,
);
ChatMessage message(int n, {bool mine = false, bool read = false}) =>
    ChatMessage(
      id: 'message-$n',
      conversationId: 'conversation-1',
      senderId: mine ? 'profile-1' : 'member-2',
      recipientId: mine ? 'member-2' : 'profile-1',
      content: 'Bonjour $n',
      isRead: read,
      createdAt: DateTime.utc(2026, 12, 11, 12, n),
    );
TestHarness? active;
void notificationTest(String name, WidgetTesterCallback body) =>
    testWidgets(name, (tester) async {
      try {
        await body(tester);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        active?.container.dispose();
        active = null;
        await tester.pumpAndSettle();
      }
    });
Future<FakeMessaging> setup(
  WidgetTester tester, {
  String route = '/discover',
  String locale = 'fr',
  FakeMessaging? messaging,
}) async {
  final repo = (messaging ?? FakeMessaging())
    ..inbox = [summary]
    ..conversationId = 'conversation-1';
  addTearDown(repo.close);
  active = await pumpApp(
    tester,
    messaging: repo,
    auth: FakeAuth(identity: const AuthIdentity('user-1', 'a@example.test')),
    preferences: {'rencontre.locale': locale},
  );
  active!.container.read(routerProvider).go(route);
  await tester.pumpAndSettle();
  return repo;
}

Future<void> emit(
  WidgetTester tester,
  FakeMessaging repo,
  ChatMessage row, {
  bool insert = true,
}) async {
  repo.history.add(row);
  repo.inboxChanges.add(MessageChange(message: row, isInsert: insert));
  repo.threadChanges.add(MessageChange(message: row, isInsert: insert));
  await tester.pumpAndSettle();
}

class HeldConversations extends FakeMessaging {
  bool hold = false;
  final result = Completer<List<ConversationSummary>>();
  @override
  Future<List<ConversationSummary>> conversations() =>
      hold ? result.future : super.conversations();
}

void main() {
  notificationTest(
    'incoming insert shows a compact banner and tapping opens its conversation',
    (tester) async {
      final repo = await setup(tester);
      await emit(tester, repo, message(1));
      expect(find.text('Nouveau message de Yasmine'), findsOneWidget);
      expect(find.text('Bonjour 1'), findsOneWidget);
      await tester.tap(find.text('Nouveau message de Yasmine'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('new-message-banner')), findsNothing);
      expect(find.byKey(const ValueKey('message-draft')), findsOneWidget);
    },
  );
  notificationTest(
    'read updates, own sends, read messages and reconnects never notify',
    (tester) async {
      final repo = await setup(tester);
      await emit(tester, repo, message(1), insert: false);
      await emit(tester, repo, message(2, mine: true));
      await emit(tester, repo, message(3, read: true));
      repo.inboxChanges.add(const MessageChange(resync: true));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('new-message-banner')), findsNothing);
    },
  );
  notificationTest(
    'ignored or unavailable conversations never expose a notification',
    (tester) async {
      final repo = await setup(tester);
      repo.inbox = [];
      await emit(tester, repo, message(1));
      expect(find.text('Nouveau message de Yasmine'), findsNothing);
      expect(find.byKey(const ValueKey('new-message-banner')), findsNothing);
    },
  );
  notificationTest(
    'duplicate delivery does not notify twice and dismissal works',
    (tester) async {
      final repo = await setup(tester);
      final row = message(1);
      await emit(tester, repo, row);
      await tester.tap(find.byKey(const ValueKey('dismiss-message-banner')));
      await tester.pumpAndSettle();
      await emit(tester, repo, row);
      expect(find.byKey(const ValueKey('new-message-banner')), findsNothing);
      await emit(tester, repo, message(2));
      expect(find.text('Bonjour 2'), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('new-message-banner')), findsNothing);
    },
  );
  notificationTest('visible messages in the active chat suppress banners', (
    tester,
  ) async {
    final repo = await setup(tester, route: '/messages/member-2');
    await emit(tester, repo, message(1));
    expect(find.text('Bonjour 1'), findsOneWidget);
    expect(find.byKey(const ValueKey('new-message-banner')), findsNothing);
  });
  notificationTest('reading older messages still allows a new-message banner', (
    tester,
  ) async {
    final repo = await setup(tester);
    repo.history = List.generate(30, (i) => message(i));
    active!.container.read(routerProvider).go('/messages/member-2');
    await tester.pumpAndSettle();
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
    await emit(tester, repo, message(31));
    expect(find.byKey(const ValueKey('new-message-banner')), findsOneWidget);
  });
  notificationTest('edit screens keep receiving new message alerts', (
    tester,
  ) async {
    final repo = await setup(tester, route: '/profile/edit');
    await emit(tester, repo, message(1));
    expect(find.byKey(const ValueKey('new-message-banner')), findsOneWidget);
  });
  notificationTest(
    'background delivery stays silent and logout clears visible previews',
    (tester) async {
      final repo = await setup(tester);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await emit(tester, repo, message(1));
      expect(find.byKey(const ValueKey('new-message-banner')), findsNothing);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('new-message-banner')), findsNothing);
      await emit(tester, repo, message(2));
      expect(find.byKey(const ValueKey('new-message-banner')), findsOneWidget);
      active!.auth.emit(null);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('new-message-banner')), findsNothing);
      expect(find.text('Bonjour 2'), findsNothing);
    },
  );
  notificationTest(
    'logout discards notifications waiting for sender verification',
    (tester) async {
      final repo = HeldConversations();
      await setup(tester, messaging: repo);
      repo.hold = true;
      await emit(tester, repo, message(1));
      active!.auth.emit(null);
      await tester.pumpAndSettle();
      repo.result.complete([summary]);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('new-message-banner')), findsNothing);
      expect(find.text('Bonjour 1'), findsNothing);
    },
  );
  for (final locale in ['fr', 'en', 'ar']) {
    notificationTest('$locale banner fits narrow screens and large text', (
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
      final repo = await setup(tester, locale: locale);
      await emit(tester, repo, message(1));
      expect(find.byKey(const ValueKey('new-message-banner')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('dismiss-message-banner')).hitTestable(),
        findsOneWidget,
      );
      expect(tester.takeException(), null);
    });
  }
}
