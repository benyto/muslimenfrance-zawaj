import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:rencontre/app/router.dart';
import 'package:rencontre/core/auth/auth_repository.dart';
import 'package:rencontre/core/network/app_failure.dart';
import 'package:rencontre/features/photos/photo_access_repository.dart';
import 'package:rencontre/features/photos/photo_access_controller.dart';
import 'package:rencontre/features/profiles/profile_models.dart';
import 'test_support.dart';

class AccessMembers extends FakeMembers {
  String status = 'none';
  List<String> publicKeys = [];
  final signedKeys = <String>[];
  @override
  Future<Map<String, String>> signPhotos(
    List<String> keys, {
    String variant = 'thumb',
  }) async {
    signedKeys.addAll(keys);
    return {};
  }

  @override
  Future<ProfileDetail> profileDetail(String id) async =>
      ProfileDetail.fromJson({
        'id': id,
        'nickname': 'Yasmine',
        'age': 28,
        'photo_access_status': status,
        'private_photo_count': status == 'granted' ? 0 : 2,
        'photo_keys': status == 'granted'
            ? [...publicKeys, 'member-2/private-photo']
            : publicKeys,
      });
}

const pending = PhotoAccessEntry(
  viewerId: 'member-2',
  nickname: 'Yasmine',
  status: 'pending',
);
const granted = PhotoAccessEntry(
  viewerId: 'member-3',
  nickname: 'Sara',
  status: 'granted',
);
TestHarness? active;
void accessTest(String name, WidgetTesterCallback body) =>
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
Future<TestHarness> showAccess(
  WidgetTester tester,
  FakePhotoAccess access, {
  FakeMembers? members,
  String route = '/photo-access',
  String locale = 'fr',
  String mode = 'light',
}) async {
  final harness = await pumpApp(
    tester,
    photoAccess: access,
    members: members ?? AccessMembers(),
    auth: FakeAuth(identity: const AuthIdentity('user-1', 'a@example.test')),
    preferences: {'rencontre.locale': locale, 'rencontre.theme': mode},
  );
  active = harness;
  harness.container.read(routerProvider).go(route);
  await tester.pumpAndSettle();
  return harness;
}

void main() {
  test(
    'RPC contract never lets clients choose an owner or write a grant row directly',
    () async {
      final requests = <http.Request>[];
      final client = SupabaseClient(
        'https://project.supabase.co',
        'publishable',
        httpClient: MockClient((request) async {
          requests.add(request);
          return http.Response(
            request.url.path.endsWith('get_my_photo_access')
                ? '[{"viewer_profile_id":"viewer","nickname":"Yasmine","status":"pending"},{"viewer_profile_id":"denied","status":"denied"}]'
                : 'null',
            200,
            request: request,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(client.dispose);
      final repo = SupabasePhotoAccessRepository(client);
      expect((await repo.entries()).single.viewerId, 'viewer');
      await repo.request('owner');
      expect(requests.last.url.path, '/rest/v1/rpc/request_photo_access');
      expect(jsonDecode(requests.last.body), {'p_owner_profile_id': 'owner'});
      await repo.setAccess('viewer', grant: true);
      expect(requests.last.url.path, '/rest/v1/rpc/set_photo_access');
      expect(jsonDecode(requests.last.body), {
        'p_viewer_profile_id': 'viewer',
        'p_grant': true,
      });
      await repo.setAccess('viewer', grant: false);
      expect(jsonDecode(requests.last.body), {
        'p_viewer_profile_id': 'viewer',
        'p_grant': false,
      });
      expect(requests.length, 4);
    },
  );
  test(
    'unknown access fails closed and denied access retains requester privacy',
    () {
      final members = {'id': 'member', 'nickname': 'Yasmine', 'age': 28};
      expect(
        ProfileDetail.fromJson(members).photoAccessStatus,
        PhotoAccessStatus.unknown,
      );
      expect(
        ProfileDetail.fromJson({
          ...members,
          'photo_access_status': 'denied',
        }).photoAccessStatus,
        PhotoAccessStatus.pending,
      );
    },
  );
  accessTest('request access is single-flight and becomes request sent', (
    tester,
  ) async {
    final access = FakePhotoAccess()..gate = Completer<void>();
    final members = AccessMembers();
    final harness = await showAccess(
      tester,
      access,
      members: members,
      route: '/profile/member-2',
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('request-photo-access')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('request-photo-access')));
    await tester.pump();
    expect(access.requests, ['member-2']);
    expect(
      await harness.container
          .read(photoAccessActionProvider('member-2').notifier)
          .request(),
      false,
    );
    members.status = 'pending';
    access.gate!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Demande envoyée'), findsOneWidget);
    expect(find.byKey(const ValueKey('request-photo-access')), findsNothing);
  });
  accessTest(
    'declined access remains request sent with no repeat request button',
    (tester) async {
      await showAccess(
        tester,
        FakePhotoAccess(),
        members: AccessMembers()..status = 'denied',
        route: '/profile/member-2',
      );
      expect(find.text('Demande envoyée'), findsOneWidget);
      expect(find.byKey(const ValueKey('request-photo-access')), findsNothing);
    },
  );
  accessTest(
    'revocation replaces cached private photos with locked gallery placeholders',
    (tester) async {
      final members = AccessMembers()..status = 'granted';
      final harness = await showAccess(
        tester,
        FakePhotoAccess(),
        members: members,
        route: '/profile/member-2',
      );
      expect(
        find.byKey(const ValueKey('profile-photo-carousel')),
        findsOneWidget,
      );
      harness.container.read(routerProvider).push('/profile/member-2/photos');
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('fullscreen-photo-pages')),
        findsOneWidget,
      );
      members.status = 'pending';
      await tester.tap(find.byTooltip('Actualiser'));
      await tester.pumpAndSettle();
      expect(find.byType(InteractiveViewer).hitTestable(), findsNothing);
      expect(
        find.byKey(const ValueKey('private-photo-placeholder')).hitTestable(),
        findsOneWidget,
      );
      harness.container.read(routerProvider).pop();
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('profile-photo-carousel')),
        findsOneWidget,
      );
      expect(find.text('Demande envoyée').hitTestable(), findsOneWidget);
    },
  );
  accessTest(
    'locked slots appear alongside public photos and can request access in fullscreen',
    (tester) async {
      final members = AccessMembers()..publicKeys = ['member-2/public-photo'];
      final access = FakePhotoAccess();
      final harness = await showAccess(
        tester,
        access,
        members: members,
        route: '/profile/member-2',
      );
      expect(find.text('1 sur 3'), findsOneWidget);
      expect(members.signedKeys.toSet(), {'member-2/public-photo'});
      harness.container
          .read(routerProvider)
          .push('/profile/member-2/photos?index=1');
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('private-photo-placeholder')).hitTestable(),
        findsOneWidget,
      );
      expect(find.byTooltip('Zoomer la photo'), findsNothing);
      await tester.tap(
        find.byKey(const ValueKey('request-photo-access')).hitTestable(),
      );
      await tester.pumpAndSettle();
      expect(access.requests, ['member-2']);
      expect(find.text('Demande envoyée').hitTestable(), findsOneWidget);
      expect(members.signedKeys.toSet(), {'member-2/public-photo'});
      members.status = 'granted';
      await tester.tap(find.byTooltip('Actualiser'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('private-photo-placeholder')).hitTestable(),
        findsNothing,
      );
      expect(members.signedKeys, contains('member-2/private-photo'));
    },
  );
  accessTest('owner approves, declines and confirms revocation', (
    tester,
  ) async {
    final access = FakePhotoAccess()..rows = [pending, granted];
    await showAccess(tester, access);
    expect(find.byType(NavigationBar), findsNothing);
    await tester.tap(find.byKey(const ValueKey('grant-access-member-2')));
    await tester.pumpAndSettle();
    expect(access.decisions, [('member-2', true)]);
    await tester.tap(find.byKey(const ValueKey('remove-access-member-3')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(access.decisions.length, 1);
    await tester.tap(find.byKey(const ValueKey('remove-access-member-3')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Retirer l’accès'));
    await tester.pumpAndSettle();
    expect(access.decisions.last, ('member-3', false));
    access.rows = [pending];
    active!.container.invalidate(myPhotoAccessProvider);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('remove-access-member-2')));
    await tester.pumpAndSettle();
    expect(access.decisions.last, ('member-2', false));
    expect(
      find.text('Aucune demande ni autorisation pour le moment.'),
      findsOneWidget,
    );
  });
  accessTest(
    'mutation failures stay visible without automatic retry or a fake grant',
    (tester) async {
      final access = FakePhotoAccess()
        ..rows = [pending]
        ..failure = const AppFailure(FailureKind.network);
      await showAccess(tester, access);
      await tester.tap(find.byKey(const ValueKey('grant-access-member-2')));
      await tester.pumpAndSettle();
      expect(access.decisions.length, 1);
      expect(access.rows.single.status, 'pending');
      expect(
        find.text('Vérifiez votre connexion et réessayez.'),
        findsOneWidget,
      );
    },
  );
  accessTest(
    'pending owners can revoke access but cannot request others photos',
    (tester) async {
      final access = FakePhotoAccess()..rows = [granted];
      final harness = await showAccess(
        tester,
        access,
        members: AccessMembers()..profile = member(status: 'pending'),
      );
      expect(find.text('Sara'), findsOneWidget);
      expect(
        await harness.container
            .read(photoAccessActionProvider('member-3').notifier)
            .request(),
        false,
      );
      expect(access.requests, isEmpty);
      await tester.tap(find.byKey(const ValueKey('remove-access-member-3')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Retirer l’accès'));
      await tester.pumpAndSettle();
      expect(access.decisions.single, ('member-3', false));
    },
  );
  accessTest('logout during an approval cannot restore private access state', (
    tester,
  ) async {
    final access = FakePhotoAccess()
      ..rows = [pending]
      ..gate = Completer<void>();
    final harness = await showAccess(tester, access);
    await tester.tap(find.byKey(const ValueKey('grant-access-member-2')));
    await tester.pump();
    harness.auth.emit(null);
    await tester.pumpAndSettle();
    access.gate!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Yasmine'), findsNothing);
    expect(find.text('Adresse email'), findsOneWidget);
  });
  accessTest('chat sharing requires confirmation and can be revoked', (
    tester,
  ) async {
    final access = FakePhotoAccess();
    await showAccess(tester, access, route: '/messages/member-2');
    await tester.tap(find.byKey(const ValueKey('share-private-photos')));
    await tester.pumpAndSettle();
    expect(access.decisions, isEmpty);
    await tester.tap(find.widgetWithText(FilledButton, 'Autoriser'));
    await tester.pumpAndSettle();
    expect(access.decisions.single, ('member-2', true));
    await tester.tap(find.byKey(const ValueKey('share-private-photos')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Retirer l’accès'));
    await tester.pumpAndSettle();
    expect(access.decisions.last, ('member-2', false));
  });
  accessTest('management is reachable from own profile and settings', (
    tester,
  ) async {
    final harness = await showAccess(
      tester,
      FakePhotoAccess(),
      route: '/profile',
    );
    await tester.tap(find.byKey(const ValueKey('manage-photo-access')));
    await tester.pumpAndSettle();
    expect(find.text('Accès aux photos privées'), findsOneWidget);
    harness.container.read(routerProvider).go('/settings');
    await tester.pumpAndSettle();
    final entry = find.widgetWithText(ListTile, 'Accès aux photos privées');
    await tester.ensureVisible(entry);
    await tester.pumpAndSettle();
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(
      find.text('Aucune demande ni autorisation pour le moment.'),
      findsOneWidget,
    );
  });
  for (final locale in ['fr', 'en', 'ar']) {
    accessTest(
      '$locale private-only fullscreen gallery keeps request control visible at large text',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          tester.platformDispatcher.clearTextScaleFactorTestValue();
        });
        await showAccess(
          tester,
          FakePhotoAccess(),
          route: '/profile/member-2/photos',
          locale: locale,
        );
        expect(
          find.byKey(const ValueKey('private-photo-placeholder')).hitTestable(),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('request-photo-access')).hitTestable(),
          findsOneWidget,
        );
        expect(find.byType(InteractiveViewer), findsNothing);
        expect(tester.takeException(), null);
      },
    );
  }
  for (final locale in ['fr', 'en', 'ar']) {
    for (final mode in ['light', 'dark']) {
      accessTest('$locale access management supports large text in $mode', (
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
        await showAccess(
          tester,
          FakePhotoAccess()..rows = [pending, granted],
          locale: locale,
          mode: mode,
        );
        expect(
          find.byKey(const ValueKey('grant-access-member-2')),
          findsOneWidget,
        );
        expect(tester.takeException(), null);
      });
    }
  }
}
