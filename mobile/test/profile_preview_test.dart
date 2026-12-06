import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rencontre/app/router.dart';
import 'package:rencontre/core/auth/auth_repository.dart';
import 'package:rencontre/features/profiles/profile_completion.dart';
import 'package:rencontre/features/profiles/profile_models.dart';
import 'test_support.dart';

class OwnerMembers extends FakeMembers {
  int publicDetailCalls = 0;
  @override
  Future<ProfileDetail> profileDetail(String id) {
    publicDetailCalls++;
    return super.profileDetail(id);
  }

  @override
  Future<void> saveProfile(
    String userId,
    ProfileEdit input, {
    required bool recordConsent,
    required String consentVersion,
  }) async {
    await super.saveProfile(
      userId,
      input,
      recordConsent: recordConsent,
      consentVersion: consentVersion,
    );
    profile = MemberProfile.fromJson({
      ...input.toRow(userId),
      'id': 'profile-1',
      'moderation_status': 'approved',
      'bio_pending': input.bio,
      'looking_for_pending': input.lookingFor,
      'special_category_consent_version': consentVersion,
    });
  }
}

MemberProfile completeMember({String bio = 'About me', String? pending}) =>
    MemberProfile(
      id: 'profile-1',
      userId: 'user-1',
      nickname: 'Amira',
      gender: 'female',
      birthdate: DateTime(1990, 3, 10),
      status: 'approved',
      origins: ['FR'],
      languages: ['fr'],
      bio: bio,
      bioPending: pending,
      lookingFor: 'Marriage',
      consentVersion: '2026-11-15',
      attributes: const ProfileAttributes(
        height: 170,
        weight: 65,
        eyeColor: 'brown',
        hairColor: 'black',
        bodyType: 'athletic',
        educationLevel: 'master',
        occupation: 'Teacher',
        employmentStatus: 'employee',
        incomeRange: 'Example',
        ethnicity: 'Example',
        religion: 'islam',
        religiosityLevel: 'practicing',
        relationshipGoal: 'marriage',
        smoker: 'no',
        drinker: 'never',
        hasChildren: false,
        wantsChildren: 'yes',
        communeInseeCode: '75056',
        interests: ['Reading'],
      ),
    );
void main() {
  test(
    'completion counts optional fields, false children, pending text and photos',
    () {
      expect(computeProfileCompletion(null, 0), 0);
      expect(computeProfileCompletion(completeMember(), 1), 100);
      expect(computeProfileCompletion(completeMember(), 0), 96);
      expect(
        computeProfileCompletion(
          completeMember(bio: '', pending: 'Awaiting review'),
          1,
        ),
        100,
      );
      expect(profileCompletionThreshold, 90);
      expect(computeProfileCompletion(member(), 0), 8);
    },
  );
  test(
    'owner projection preserves pending text, origins and photos with calendar age',
    () {
      final owner = completeMember(
        bio: 'Published',
        pending: 'Awaiting review',
      );
      final detail = ProfileDetail.fromOwner(owner, [
        'profile-1/photo',
      ], today: DateTime(2026, 3, 9));
      expect(detail.age, 35);
      expect(detail.bio, 'Awaiting review');
      expect(detail.origins, ['FR']);
      expect(detail.photoKeys, ['profile-1/photo']);
      expect(detail.attributes.hasChildren, false);
      expect(
        ProfileDetail.fromOwner(owner, [], today: DateTime(2026, 3, 10)).age,
        36,
      );
    },
  );
  testWidgets(
    'My profile shows saved owner data with sticky completion and a separate edit action',
    (tester) async {
      final members = OwnerMembers();
      final harness = await pumpApp(
        tester,
        members: members,
        auth: FakeAuth(
          identity: const AuthIdentity('user-1', 'a@example.test'),
        ),
      );
      await tester.tap(find.text('Mon profil'));
      await tester.pumpAndSettle();
      expect(find.text('Amira'), findsOneWidget);
      expect(find.text('🇫🇷'), findsOneWidget);
      expect(find.byType(Form), findsNothing);
      expect(find.byKey(const ValueKey('profile-completion')), findsOneWidget);
      final edit = find.byKey(const ValueKey('edit-my-profile'));
      expect(edit.hitTestable(), findsOneWidget);
      final position = tester.getCenter(edit);
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -600),
      );
      await tester.pumpAndSettle();
      expect(tester.getCenter(edit), position);
      await tester.tap(edit);
      await tester.pumpAndSettle();
      expect(find.byType(Form), findsOneWidget);
      final nickname = find.byKey(const ValueKey('profile-nickname'));
      await tester.enterText(nickname, 'Amina');
      final save = find.widgetWithText(FilledButton, 'Enregistrer');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      harness.container.read(routerProvider).pop();
      await tester.pumpAndSettle();
      expect(find.text('Amina'), findsOneWidget);
      expect(members.publicDetailCalls, 0);
    },
  );
  testWidgets(
    'completion reminder disappears at or above 90 percent while edit remains',
    (tester) async {
      await pumpApp(
        tester,
        members: OwnerMembers()..profile = completeMember(),
        auth: FakeAuth(
          identity: const AuthIdentity('user-1', 'a@example.test'),
        ),
      );
      await tester.tap(find.text('Mon profil'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('profile-completion')), findsNothing);
      expect(find.byKey(const ValueKey('edit-my-profile')), findsOneWidget);
    },
  );
  testWidgets(
    'pending profiles have an owner view and edit access but cannot discover other members',
    (tester) async {
      final members = OwnerMembers()..profile = member(status: 'pending');
      final harness = await pumpApp(
        tester,
        members: members,
        auth: FakeAuth(
          identity: const AuthIdentity('user-1', 'a@example.test'),
        ),
      );
      expect(find.text('Amira'), findsOneWidget);
      expect(
        find.text('Votre profil est en cours de vérification'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('edit-my-profile')), findsOneWidget);
      harness.container.read(routerProvider).go('/profile/profile-1/photos');
      await tester.pumpAndSettle();
      expect(find.text('Photo non disponible'), findsOneWidget);
      harness.container.read(routerProvider).go('/profile/member-2');
      await tester.pumpAndSettle();
      expect(
        harness.container
            .read(routerProvider)
            .routeInformationProvider
            .value
            .uri
            .path,
        '/profile',
      );
      expect(members.publicDetailCalls, 0);
    },
  );
  testWidgets(
    'a new account still enters profile creation before an owner view exists',
    (tester) async {
      final harness = await pumpApp(
        tester,
        members: OwnerMembers()..profile = null,
        auth: FakeAuth(
          identity: const AuthIdentity('user-1', 'a@example.test'),
        ),
      );
      expect(
        harness.container
            .read(routerProvider)
            .routeInformationProvider
            .value
            .uri
            .path,
        '/profile/edit',
      );
      expect(find.text('Faisons connaissance'), findsOneWidget);
      expect(find.byKey(const ValueKey('own-profile-actions')), findsNothing);
    },
  );
  for (final locale in ['fr', 'en', 'ar']) {
    for (final mode in ['light', 'dark']) {
      testWidgets(
        '$locale owner view keeps completion and edit accessible at large text in $mode',
        (tester) async {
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
            members: OwnerMembers()..profile = member(status: 'pending'),
            auth: FakeAuth(
              identity: const AuthIdentity('user-1', 'a@example.test'),
            ),
            preferences: {'rencontre.locale': locale, 'rencontre.theme': mode},
          );
          final edit = find.byKey(const ValueKey('edit-my-profile'));
          expect(edit.hitTestable(), findsOneWidget);
          expect(
            find.byKey(const ValueKey('profile-completion')),
            findsOneWidget,
          );
          expect(
            Directionality.of(tester.element(edit)),
            locale == 'ar' ? TextDirection.rtl : TextDirection.ltr,
          );
          expect(tester.takeException(), null);
        },
      );
    }
  }
}
