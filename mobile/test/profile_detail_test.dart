import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rencontre/app/router.dart';
import 'package:rencontre/core/auth/auth_repository.dart';
import 'package:rencontre/features/profiles/profile_models.dart';
import 'package:rencontre/features/profiles/profile_section.dart';
import 'package:rencontre/core/widgets/origin_flags.dart';
import 'test_support.dart';

class DetailMembers extends FakeMembers {
  int hiddenPhotos = 2;
  List<String> photos = [
    'member-2/photo-a',
    'member-2/photo-b',
    'member-2/photo-c',
  ];
  final signedKeys = <List<String>>[];
  @override
  Future<ProfileDetail> profileDetail(
    String id,
  ) async => ProfileDetail.fromJson({
    'id': id,
    'nickname': 'Yasmine',
    'age': 28,
    'commune_nom': 'Paris',
    'bio':
        'J’aime les conversations sincères, les voyages et les dimanches en famille.',
    'looking_for':
        'Construire une relation sérieuse avec une personne bienveillante.',
    'origin_country_codes': ['FR', 'MA'],
    'languages_spoken': ['fr', 'ar'],
    'height': 170,
    'eye_color': 'brown',
    'hair_color': 'black',
    'body_type': 'athletic',
    'education_level': 'master',
    'occupation': 'Enseignante',
    'employment_status': 'employee',
    'religion': 'islam',
    'religiosity_level': 'practicing',
    'relationship_goal': 'marriage',
    'has_children': false,
    'wants_children': 'yes',
    'smoker': 'no',
    'interests': ['Lecture', 'Voyages', 'Cuisine'],
    'photo_keys': photos,
    'private_photo_count': hiddenPhotos,
  });
  @override
  Future<Map<String, String>> signPhotos(
    List<String> keys, {
    String variant = 'thumb',
  }) async {
    signedKeys.add(keys);
    return {}; // Exercise loading/unavailable photos without network requests.
  }
}

TestHarness? activeDetail;

Future<TestHarness> showDetail(
  WidgetTester tester, {
  DetailMembers? members,
  String locale = 'fr',
  String mode = 'light',
}) async {
  final harness = await pumpApp(
    tester,
    members: members ?? DetailMembers(),
    auth: FakeAuth(identity: const AuthIdentity('user-1', 'a@example.test')),
    preferences: {'rencontre.locale': locale, 'rencontre.theme': mode},
  );
  activeDetail = harness;
  harness.container.read(routerProvider).push('/profile/member-2');
  await tester.pumpAndSettle();
  return harness;
}

void detailTest(String name, WidgetTesterCallback body) {
  testWidgets(name, (tester) async {
    try {
      await body(tester);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      activeDetail?.container.dispose();
      activeDetail = null;
      await tester.pumpAndSettle();
    }
  });
}

void main() {
  detailTest(
    'detail groups readable facts into cards and omits absent sections',
    (tester) async {
      await showDetail(tester);
      expect(find.byType(ProfileSection), findsNWidgets(7));
      expect(find.text('À propos'), findsOneWidget);
      expect(find.text('Sa recherche'), findsOneWidget);
      expect(find.text('Famille et mode de vie'), findsOneWidget);
      expect(find.byIcon(Icons.lock_outline), findsWidgets);
      expect(find.text('Mariage'), findsOneWidget);
      expect(find.text('Islam'), findsOneWidget);
      expect(find.text('Tranche de revenus'), findsNothing);
      expect(find.byType(ProfileFacts), findsNWidgets(4));
      expect(find.byType(OriginFlags), findsOneWidget);
      expect(find.text('🇫🇷'), findsOneWidget);
      expect(find.text('🇲🇦'), findsOneWidget);
    },
  );
  detailTest(
    'tapped photo opens at the selected index with full-screen paging, zoom and close',
    (tester) async {
      final members = DetailMembers();
      await showDetail(tester, members: members);
      final carousel = find.byKey(const ValueKey('profile-photo-carousel'));
      await tester.drag(carousel, const Offset(-700, 0));
      await tester.pumpAndSettle();
      expect(find.text('2 sur 5'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('profile-photo-1')));
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.text('2 sur 5'), findsOneWidget);
      final pages = find.byKey(const ValueKey('fullscreen-photo-pages'));
      await tester.drag(pages, const Offset(-700, 0));
      await tester.pumpAndSettle();
      expect(find.text('3 sur 5'), findsOneWidget);
      await tester.tap(find.byTooltip('Agrandir la photo'));
      await tester.pumpAndSettle();
      final viewer = tester.widget<InteractiveViewer>(
        find.byType(InteractiveViewer).hitTestable().first,
      );
      expect(viewer.transformationController!.value.getMaxScaleOnAxis(), 2.5);
      expect(
        tester.widget<PageView>(pages).physics,
        isA<NeverScrollableScrollPhysics>(),
      );
      await tester.tap(find.byTooltip('Réinitialiser le zoom'));
      await tester.pumpAndSettle();
      expect(viewer.transformationController!.value.getMaxScaleOnAxis(), 1);
      await tester.tap(find.byTooltip('Photo précédente'));
      await tester.pumpAndSettle();
      expect(find.text('2 sur 5'), findsOneWidget);
      await tester.tap(find.byTooltip('Fermer'));
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.text('2 sur 5'), findsOneWidget);
      expect(members.signedKeys.last.toSet(), members.photos.toSet());
    },
  );
  detailTest(
    'gallery double tap toggles zoom and signing out removes the gallery',
    (tester) async {
      final harness = await showDetail(tester);
      await tester.tap(find.byKey(const ValueKey('profile-photo-0')));
      await tester.pumpAndSettle();
      final photo = find.byType(InteractiveViewer).hitTestable().first;
      await tester.tapAt(tester.getCenter(photo));
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tapAt(tester.getCenter(photo));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Réinitialiser le zoom'), findsOneWidget);
      harness.auth.emit(null);
      await tester.pumpAndSettle();
      expect(find.byType(InteractiveViewer), findsNothing);
      expect(find.text('Recevoir un code'), findsOneWidget);
    },
  );
  detailTest(
    'pinching a photo scales it and suspends swipe paging until zoom resets',
    (tester) async {
      await showDetail(tester);
      await tester.tap(find.byKey(const ValueKey('profile-photo-0')));
      await tester.pumpAndSettle();
      final photo = find.byType(InteractiveViewer).hitTestable().first;
      final center = tester.getCenter(photo);
      final left = await tester.startGesture(
        center - const Offset(40, 0),
        pointer: 1,
      );
      final right = await tester.startGesture(
        center + const Offset(40, 0),
        pointer: 2,
      );
      await tester.pump();
      await left.moveTo(center - const Offset(100, 0));
      await right.moveTo(center + const Offset(100, 0));
      await tester.pump();
      await left.up();
      await right.up();
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<InteractiveViewer>(photo)
            .transformationController!
            .value
            .getMaxScaleOnAxis(),
        greaterThan(1),
      );
      final pages = find.byKey(const ValueKey('fullscreen-photo-pages'));
      expect(
        tester.widget<PageView>(pages).physics,
        isA<NeverScrollableScrollPhysics>(),
      );
      await tester.tap(find.byTooltip('Réinitialiser le zoom'));
      await tester.pumpAndSettle();
      expect(tester.widget<PageView>(pages).physics, isA<PageScrollPhysics>());
    },
  );
  detailTest(
    'gallery clamps deep-linked indices and supports an empty photo list',
    (tester) async {
      final members = DetailMembers();
      final harness = await showDetail(tester, members: members);
      harness.container
          .read(routerProvider)
          .go('/profile/member-2/photos?index=999');
      await tester.pumpAndSettle();
      expect(find.text('5 sur 5'), findsOneWidget);
      await tester.tap(find.byTooltip('Fermer'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('profile-photo-carousel')),
        findsOneWidget,
      );
      members.photos = [];
      members.hiddenPhotos = 0;
      harness.container
          .read(routerProvider)
          .go('/profile/member-3/photos?index=-1');
      await tester.pumpAndSettle();
      expect(find.byType(PageView), findsNothing);
      expect(find.text('Photo non disponible'), findsOneWidget);
    },
  );
  for (final locale in ['fr', 'en', 'ar']) {
    for (final mode in ['light', 'dark']) {
      detailTest(
        '$locale detail and gallery remain readable at large text in $mode mode',
        (tester) async {
          tester.view.physicalSize = const Size(320, 640);
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = 2;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
            tester.platformDispatcher.clearTextScaleFactorTestValue();
          });
          await showDetail(tester, locale: locale, mode: mode);
          expect(tester.takeException(), null);
          final photo = find.byKey(const ValueKey('profile-photo-0'));
          await tester.ensureVisible(photo);
          await tester.tap(photo);
          await tester.pumpAndSettle();
          expect(find.byType(NavigationBar), findsNothing);
          expect(tester.takeException(), null);
          expect(
            Directionality.of(
              tester.element(find.byType(InteractiveViewer).first),
            ),
            locale == 'ar' ? TextDirection.rtl : TextDirection.ltr,
          );
        },
      );
    }
  }
}
