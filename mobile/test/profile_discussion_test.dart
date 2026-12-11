import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rencontre/app/router.dart';
import 'package:rencontre/core/auth/auth_repository.dart';
import 'package:rencontre/features/messaging/message_models.dart';
import 'package:rencontre/features/messaging/messaging_controller.dart';
import 'test_support.dart';

const counts = ConversationSummary(
  id: 'conversation-1',
  peerId: 'member-2',
  nickname: 'Yasmine',
  messageCount: 12,
  unread: 3,
);
Future<TestHarness> showProfiles(
  WidgetTester tester,
  FakeMessaging repo, {
  String layout = 'cards',
  String locale = 'fr',
}) async {
  addTearDown(repo.close);
  return pumpApp(
    tester,
    messaging: repo,
    auth: FakeAuth(identity: const AuthIdentity('user-1', 'a@example.test')),
    preferences: {
      'rencontre.locale': locale,
      'rencontre.profile-list-layout': layout,
    },
  );
}

Future<void> reveal(WidgetTester tester, Finder finder) async {
  for (
    var attempt = 0;
    attempt < 20 && finder.hitTestable().evaluate().isEmpty;
    attempt++
  ) {
    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, -180),
    );
    await tester.pumpAndSettle();
  }
}

void main() {
  test('conversation totals support both new and older RPC responses', () {
    final row = {
      'conversation_id': 'c',
      'other_profile_id': 'p',
      'other_nickname': 'Yasmine',
      'message_count': 17,
      'unread_count': 4,
    };
    final parsed = ConversationSummary.fromJson(row);
    expect(parsed.messageCount, 17);
    expect(parsed.unread, 4);
    row.remove('message_count');
    expect(ConversationSummary.fromJson(row).messageCount, null);
  });
  for (final layout in ['cards', 'rows']) {
    testWidgets('$layout show only unread counts and resume existing chats', (
      tester,
    ) async {
      final repo = FakeMessaging()
        ..inbox = [counts]
        ..conversationId = 'conversation-1';
      final harness = await showProfiles(tester, repo, layout: layout);
      expect(find.byTooltip('12 messages'), findsNothing);
      expect(find.byTooltip('3 nouveaux'), findsOneWidget);
      expect(find.text('Reprendre la discussion'), findsNothing);
      repo.inbox = [
        const ConversationSummary(
          id: 'conversation-1',
          peerId: 'member-2',
          nickname: 'Yasmine',
          messageCount: 12,
          unread: 0,
        ),
      ];
      await harness.container.read(conversationsProvider.notifier).refresh();
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('discussion-unread-member-2')),
        findsNothing,
      );
      expect(find.text('0'), findsNothing);
      final action = find.byTooltip('Reprendre la discussion');
      await reveal(tester, action);
      await tester.tap(action);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('message-draft')), findsOneWidget);
      expect(find.text('Profil du membre'), findsNothing);
    });
    testWidgets('$layout hide chat controls without a discussion to resume', (
      tester,
    ) async {
      await showProfiles(tester, FakeMessaging(), layout: layout);
      expect(find.byKey(const ValueKey('discussion-member-2')), findsNothing);
      expect(find.byTooltip('0 messages'), findsNothing);
      expect(find.byTooltip('Commencer une discussion'), findsNothing);
    });
  }
  testWidgets(
    'profile detail shows the same counts, updates on refresh and resumes',
    (tester) async {
      final repo = FakeMessaging()..inbox = [counts];
      final harness = await showProfiles(tester, repo);
      harness.container.read(routerProvider).go('/profile/member-2');
      await tester.pumpAndSettle();
      expect(find.byTooltip('12 messages'), findsOneWidget);
      expect(find.byTooltip('3 nouveaux'), findsOneWidget);
      repo.inbox = [
        const ConversationSummary(
          id: 'conversation-1',
          peerId: 'member-2',
          nickname: 'Yasmine',
          messageCount: 13,
          unread: 0,
        ),
      ];
      await harness.container.read(conversationsProvider.notifier).refresh();
      await tester.pumpAndSettle();
      expect(find.byTooltip('13 messages'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('discussion-unread-member-2')),
        findsNothing,
      );
      final action = find.byKey(const ValueKey('message-member'));
      await reveal(tester, action);
      await tester.tap(action);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('message-draft')), findsOneWidget);
    },
  );
  testWidgets(
    'profile detail starts a discussion and own profile has no discussion action',
    (tester) async {
      final harness = await showProfiles(tester, FakeMessaging());
      harness.container.read(routerProvider).go('/profile/member-2');
      await tester.pumpAndSettle();
      expect(find.byTooltip('0 messages'), findsOneWidget);
      expect(find.byTooltip('Commencer une discussion'), findsOneWidget);
      harness.container.read(routerProvider).go('/profile');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('message-member')), findsNothing);
      expect(find.byTooltip('Commencer une discussion'), findsNothing);
    },
  );
  testWidgets(
    'older RPC responses retain resume without pretending total is zero',
    (tester) async {
      final repo = FakeMessaging()
        ..inbox = [
          const ConversationSummary(
            id: 'c',
            peerId: 'member-2',
            nickname: 'Yasmine',
            unread: 2,
          ),
        ];
      await showProfiles(tester, repo);
      expect(find.byTooltip('0 messages'), findsNothing);
      expect(find.byTooltip('2 nouveaux'), findsOneWidget);
      expect(find.byTooltip('Reprendre la discussion'), findsOneWidget);
    },
  );
  for (final locale in ['fr', 'en', 'ar']) {
    for (final layout in ['cards', 'rows']) {
      testWidgets(
        '$locale $layout discussion controls fit narrow screens with large text',
        (tester) async {
          tester.view.physicalSize = const Size(320, 640);
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = 2;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
            tester.platformDispatcher.clearTextScaleFactorTestValue();
          });
          await showProfiles(
            tester,
            FakeMessaging()..inbox = [counts],
            layout: layout,
            locale: locale,
          );
          final discussion = find.byKey(const ValueKey('discussion-member-2'));
          await reveal(tester, discussion);
          await tester.pumpAndSettle();
          expect(discussion, findsOneWidget);
          expect(tester.takeException(), null);
        },
      );
    }
  }
}
