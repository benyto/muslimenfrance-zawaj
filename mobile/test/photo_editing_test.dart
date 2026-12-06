import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:rencontre/core/auth/auth_repository.dart';
import 'package:rencontre/app/router.dart';
import 'package:rencontre/core/network/api_client.dart';
import 'package:rencontre/core/network/app_failure.dart';
import 'package:rencontre/features/photos/photo_repository.dart';
import 'test_support.dart';

TestHarness? activePhotoHarness;
Future<TestHarness> editProfile(
  WidgetTester tester, {
  FakePhotos? photos,
  FakeMembers? members,
  FakePhotoPicker? picker,
  String locale = 'fr',
  String mode = 'light',
  bool openPhotos = true,
}) async {
  final harness = await pumpApp(
    tester,
    photos: photos,
    members: members,
    photoPicker: picker,
    preferences: {'rencontre.locale': locale, 'rencontre.theme': mode},
    auth: FakeAuth(identity: const AuthIdentity('user-1', 'a@example.test')),
  );
  activePhotoHarness = harness;
  harness.container.read(routerProvider).go('/profile');
  await tester.pumpAndSettle();
  await tester.tap(
    find.byKey(
      ValueKey(openPhotos ? 'edit-profile-photos' : 'edit-my-profile'),
    ),
  );
  await tester.pumpAndSettle();
  return harness;
}

void photoTest(String name, WidgetTesterCallback body) =>
    testWidgets(name, (tester) async {
      try {
        await body(tester);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        activePhotoHarness?.container.dispose();
        activePhotoHarness = null;
        await tester.pumpAndSettle();
      }
    });
const sample = ProfilePhoto(
  id: 'photo-1',
  storageKey: 'profile-1/photo-1',
  status: 'pending',
  visibility: 'private',
);

class DelayedPhotos extends FakePhotos {
  final done = Completer<void>();
  @override
  Future<void> upload(Uint8List bytes, String filename) async {
    await done.future;
    await super.upload(bytes, filename);
  }
}

class DeniedPicker extends FakePhotoPicker {
  @override
  Future<XFile?> pick(String profileId, {required bool camera}) async =>
      throw PlatformException(code: 'camera_access_denied');
}

class FailedPhotos extends FakePhotos {
  int attempts = 0;
  @override
  Future<void> upload(Uint8List bytes, String filename) async {
    attempts++;
    throw const AppFailure(FailureKind.network);
  }
}

void main() {
  test(
    'multipart upload uses current bearer, correct boundary and no automatic retry',
    () async {
      final requests = <http.Request>[];
      final api = ApiClient(
        baseUrl: 'https://api.example',
        token: () async => 'test-token',
        httpClient: MockClient((request) async {
          requests.add(request);
          return http.Response('{}', 200);
        }),
      );
      await api.upload(
        '/photos',
        Uint8List.fromList([1, 2, 3]),
        'selected.jpg',
      );
      expect(requests.single.method, 'POST');
      expect(requests.single.headers['Authorization'], 'Bearer test-token');
      expect(
        requests.single.headers['content-type'],
        startsWith('multipart/form-data; boundary='),
      );
      expect(
        requests.single.body,
        contains('name="file"; filename="selected.jpg"'),
      );
      await api.delete('/photos/photo-id');
      expect(requests.last.method, 'DELETE');
      expect(requests.last.headers['content-type'], null);
      expect(requests.length, 2);
    },
  );
  test(
    'upload failures map size, format and count errors without exposing raw copy',
    () async {
      for (final (status, body, kind) in [
        (413, '{}', FailureKind.photoTooLarge),
        (400, '{}', FailureKind.invalidPhoto),
        (409, '{"code":"PHOTO_LIMIT"}', FailureKind.photoLimit),
        (429, '{}', FailureKind.rateLimit),
      ]) {
        var calls = 0;
        final api = ApiClient(
          baseUrl: 'https://api.example',
          token: () async => 'test',
          httpClient: MockClient((_) async {
            calls++;
            return http.Response(body, status);
          }),
        );
        await expectLater(
          api.upload('/photos', Uint8List(1), 'photo.jpg'),
          throwsA(isA<AppFailure>().having((e) => e.kind, 'kind', kind)),
        );
        expect(calls, 1);
      }
    },
  );
  test(
    'photo reads are bounded to owner and visibility writes only change visibility',
    () async {
      final requests = <http.Request>[];
      final client = SupabaseClient(
        'https://project.supabase.co',
        'test-publishable',
        httpClient: MockClient((request) async {
          requests.add(request);
          return http.Response(
            request.method == 'GET'
                ? '[{"id":"p","storage_key":"owner/p","moderation_status":"pending","visibility":"private"}]'
                : '',
            200,
            request: request,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(client.dispose);
      final api = ApiClient(
        baseUrl: 'https://api.example',
        token: () async => 'test',
        httpClient: MockClient((_) async => http.Response('{}', 200)),
      );
      final repo = SupabasePhotoRepository(client, api);
      expect((await repo.photos('owner')).single.visibility, 'private');
      expect(requests.single.url.queryParameters['profile_id'], 'eq.owner');
      expect(
        requests.single.url.queryParameters['order'],
        startsWith('position.asc'),
      );
      await repo.setVisibility('p', 'public');
      expect(requests.last.body, '{"visibility":"public"}');
      await expectLater(
        repo.setVisibility('p', 'approved'),
        throwsArgumentError,
      );
    },
  );
  for (final status in ['approved', 'pending']) {
    photoTest('$status profile offers independent profile and photo editing', (
      tester,
    ) async {
      final members = FakeMembers()
        ..profile = member(status: status)
        ..ownerPhotos = ['profile-1/one', 'profile-1/two'];
      final harness = await editProfile(
        tester,
        members: members,
        openPhotos: false,
      );
      expect(
        find.byKey(const ValueKey('profile-photo-carousel')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('edit-profile-photos')), findsNothing);
      expect(find.byKey(const ValueKey('add-photo-library')), findsNothing);
      harness.container.read(routerProvider).pop();
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('edit-my-profile')).hitTestable(),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('edit-profile-photos')).hitTestable(),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('edit-profile-photos')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('add-photo-library')), findsOneWidget);
      expect(find.byKey(const ValueKey('profile-nickname')), findsNothing);
      expect(find.text('Enregistrer'), findsNothing);
      expect(find.byType(NavigationBar), findsNothing);
      harness.container.read(routerProvider).pop();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('edit-my-profile')), findsOneWidget);
    });
  }
  photoTest(
    'save remains fixed while scrolling and edit hides the member menu',
    (tester) async {
      await editProfile(tester, openPhotos: false);
      expect(find.byType(NavigationBar), findsNothing);
      final save = find.widgetWithText(FilledButton, 'Enregistrer');
      final position = tester.getCenter(save);
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -900),
      );
      await tester.pumpAndSettle();
      expect(tester.getCenter(save), position);
      expect(save.hitTestable(), findsOneWidget);
    },
  );
  photoTest(
    'library selection uploads immediately on the dedicated photo screen',
    (tester) async {
      final photos = FakePhotos();
      final picker = FakePhotoPicker()
        ..selection = XFile.fromData(
          Uint8List.fromList([1, 2, 3]),
          path: 'selected.jpg',
        );
      final harness = await editProfile(tester, photos: photos, picker: picker);
      await tester.tap(find.byKey(const ValueKey('add-photo-library')));
      await tester.pumpAndSettle();
      expect(photos.uploads, ['selected.jpg']);
      expect(picker.sources, [false]);
      expect(find.text('En cours de validation'), findsOneWidget);
      expect(find.text('Privée'), findsOneWidget);
      expect(harness.members.saved, null);
      harness.container.read(routerProvider).pop();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('edit-my-profile')), findsOneWidget);
    },
  );
  photoTest(
    'camera cancellation sends no upload and size checks reject oversized selections',
    (tester) async {
      final photos = FakePhotos();
      final picker = FakePhotoPicker();
      await editProfile(tester, photos: photos, picker: picker);
      await tester.tap(find.byKey(const ValueKey('add-photo-camera')));
      await tester.pumpAndSettle();
      expect(photos.uploads, isEmpty);
      expect(picker.sources, [true]);
      picker.selection = XFile.fromData(
        Uint8List(maxPhotoBytes + 1),
        path: 'large.jpg',
      );
      await tester.tap(find.byKey(const ValueKey('add-photo-library')));
      await tester.pumpAndSettle();
      expect(photos.uploads, isEmpty);
      expect(
        find.text('Cette photo dépasse la limite de 12 Mo.'),
        findsOneWidget,
      );
    },
  );
  photoTest('visibility is editable and deletion requires confirmation', (
    tester,
  ) async {
    final photos = FakePhotos()..items = [sample];
    await editProfile(tester, photos: photos);
    final visibility = find.byKey(const ValueKey('photo-visibility-photo-1'));
    await tester.ensureVisible(visibility);
    await tester.tap(visibility);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publique').last);
    await tester.pumpAndSettle();
    expect(photos.visibilityChanges, [('photo-1', 'public')]);
    final remove = find.byKey(const ValueKey('delete-photo-photo-1'));
    await tester.tap(remove);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(photos.deletions, isEmpty);
    await tester.tap(remove);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Supprimer la photo'));
    await tester.pumpAndSettle();
    expect(photos.deletions, ['photo-1']);
    expect(
      find.byKey(const ValueKey('photo-visibility-photo-1')),
      findsNothing,
    );
  });
  photoTest('in-flight photo upload prevents leaving and duplicate uploads', (
    tester,
  ) async {
    final photos = DelayedPhotos();
    final picker = FakePhotoPicker()
      ..selection = XFile.fromData(Uint8List(1), path: 'photo.jpg');
    await editProfile(tester, photos: photos, picker: picker);
    await tester.tap(find.byKey(const ValueKey('add-photo-library')));
    await tester.pump();
    await tester.pump();
    expect(find.text('Enregistrer'), findsNothing);
    expect(tester.widget<PopScope>(find.byType(PopScope).last).canPop, isFalse);
    expect(
      tester
          .widget<OutlinedButton>(
            find.byKey(const ValueKey('add-photo-library')),
          )
          .onPressed,
      null,
    );
    photos.done.complete();
    await tester.pumpAndSettle();
    expect(photos.uploads.length, 1);
  });
  photoTest(
    'recovered selection asks before upload and the ten-photo cap hides add controls',
    (tester) async {
      final picker = FakePhotoPicker()
        ..recoveredFile = XFile.fromData(Uint8List(1), path: 'recovered.jpg');
      final photos = FakePhotos();
      await editProfile(tester, photos: photos, picker: picker);
      expect(find.text('Photo récupérée'), findsOneWidget);
      expect(photos.uploads, isEmpty);
      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();
      expect(photos.uploads, isEmpty);
      // Refresh from server at its limit rather than trusting a previous client count.
      photos.items = List.generate(
        10,
        (index) => ProfilePhoto(
          id: '$index',
          storageKey: 'owner/$index',
          status: 'approved',
          visibility: 'private',
        ),
      );
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('add-photo-library')), findsNothing);
      expect(
        find.text('Vous pouvez ajouter 10 photos maximum.'),
        findsOneWidget,
      );
    },
  );
  photoTest('failed upload keeps the draft and is not retried automatically', (
    tester,
  ) async {
    final photos = FailedPhotos();
    final picker = FakePhotoPicker()
      ..selection = XFile.fromData(Uint8List(1), path: 'photo.jpg');
    await editProfile(tester, photos: photos, picker: picker);
    await tester.tap(find.byKey(const ValueKey('add-photo-library')));
    await tester.pumpAndSettle();
    expect(photos.attempts, 1);
    expect(find.text('Vérifiez votre connexion et réessayez.'), findsOneWidget);
    expect(tester.widget<PopScope>(find.byType(PopScope).last).canPop, isTrue);
  });
  photoTest('camera permission denial provides a localized explanation', (
    tester,
  ) async {
    await editProfile(tester, picker: DeniedPicker());
    await tester.tap(find.byKey(const ValueKey('add-photo-camera')));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Autorisez l’accès à l’appareil photo ou aux photos dans les réglages de votre téléphone.',
      ),
      findsOneWidget,
    );
  });
  for (final locale in ['fr', 'en', 'ar']) {
    for (final mode in ['light', 'dark']) {
      photoTest('$locale populated photo editor supports large text in $mode', (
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
        await editProfile(
          tester,
          photos: FakePhotos()..items = [sample],
          locale: locale,
          mode: mode,
        );
        final field = find.byKey(const ValueKey('photo-visibility-photo-1'));
        await tester.ensureVisible(field);
        expect(find.byType(NavigationBar), findsNothing);
        expect(tester.takeException(), null);
        expect(find.byType(BackButton).hitTestable(), findsOneWidget);
      });
    }
  }
}
