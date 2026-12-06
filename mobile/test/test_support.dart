import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rencontre/app/app.dart';
import 'package:rencontre/app/preferences/preferences_controller.dart';
import 'package:rencontre/app/preferences/preferences_repository.dart';
import 'package:rencontre/app/providers.dart';
import 'package:rencontre/core/auth/auth_repository.dart';
import 'package:rencontre/core/config/app_config.dart';
import 'package:rencontre/core/config/reference_catalog.dart';
import 'package:rencontre/core/network/app_failure.dart';
import 'package:rencontre/features/profiles/member_repository.dart';
import 'package:rencontre/features/profiles/profile_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

MemberProfile member({String status = 'approved', String nickname = 'Amira'}) =>
    MemberProfile(
      id: 'profile-1',
      userId: 'user-1',
      nickname: nickname,
      gender: 'female',
      birthdate: DateTime(1990, 3, 10),
      status: status,
      origins: ['FR', 'MA'],
      languages: ['fr', 'ar'],
      consentVersion: '2026-11-15',
    );

class FakeAuth implements AuthRepository {
  FakeAuth({this.identity});
  AuthIdentity? identity;
  final controller = StreamController<AuthIdentity?>.broadcast();
  final requests = <String>[];
  final verifications = <(String, String)>[];
  AppFailure? requestFailure, verificationFailure;
  @override
  bool isAvailable = true;
  @override
  AuthIdentity? get currentIdentity => identity;
  @override
  Stream<AuthIdentity?> get identities async* {
    yield identity;
    yield* controller.stream;
  }

  void emit(AuthIdentity? next) {
    identity = next;
    controller.add(next);
  }

  @override
  Future<void> requestCode(String email) async {
    requests.add(email);
    if (requestFailure != null) throw requestFailure!;
  }

  @override
  Future<void> verifyCode(String email, String code) async {
    verifications.add((email, code));
    if (verificationFailure != null) throw verificationFailure!;
    emit(AuthIdentity('user-1', email));
  }

  @override
  Future<void> signOut() async => emit(null);
}

class FakeMembers implements MemberRepository {
  MemberProfile? profile = member();
  Object? profileError;
  final calls = <Map<String, dynamic>>[];
  List<DiscoveryProfile> items = [
    const DiscoveryProfile(
      id: 'member-2',
      nickname: 'Yasmine',
      age: 28,
      city: 'Paris',
    ),
  ];
  ProfileEdit? saved;
  final communeQueries = <String>[];
  @override
  Future<List<Commune>> searchCommunes(String query) async {
    communeQueries.add(query);
    return [const Commune(code: '75056', name: 'Paris', postalCode: '75001')];
  }

  @override
  Future<MemberProfile?> myProfile(String userId) async {
    if (profileError != null) throw profileError!;
    return profile;
  }

  @override
  Future<void> saveProfile(
    String userId,
    ProfileEdit input, {
    required bool recordConsent,
    required String consentVersion,
  }) async {
    saved = input;
  }

  @override
  Future<List<DiscoveryProfile>> discover(
    DiscoveryFilter filter, {
    int offset = 0,
  }) async {
    calls.add(filter.toRpc(offset: offset));
    return items;
  }

  @override
  Future<ProfileDetail> profileDetail(String id) async =>
      ProfileDetail.fromJson({
        'id': id,
        'nickname': 'Yasmine',
        'age': 28,
        'origin_country_codes': ['MA'],
        'languages_spoken': ['ar'],
        'photo_keys': <String>[],
      });
  @override
  Future<Map<String, String>> signPhotos(
    List<String> keys, {
    String variant = 'thumb',
  }) async => {};
}

class TestHarness {
  TestHarness(this.container, this.auth, this.members);
  final ProviderContainer container;
  final FakeAuth auth;
  final FakeMembers members;
}

Future<TestHarness> pumpApp(
  WidgetTester tester, {
  FakeAuth? auth,
  FakeMembers? members,
  Map<String, Object> preferences = const {'rencontre.locale': 'fr'},
}) async {
  SharedPreferences.setMockInitialValues(preferences);
  final repository = PreferencesRepository(
    await SharedPreferences.getInstance(),
  );
  final catalog = (await tester.runAsync(ReferenceCatalog.load))!;
  final authentication = auth ?? FakeAuth();
  final backend = members ?? FakeMembers();
  final container = ProviderContainer(
    overrides: [
      configProvider.overrideWithValue(const AppConfig(resendSeconds: 60)),
      preferencesRepositoryProvider.overrideWithValue(repository),
      catalogProvider.overrideWithValue(catalog),
      authRepositoryProvider.overrideWithValue(authentication),
      memberRepositoryProvider.overrideWithValue(backend),
    ],
  );
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    container.dispose();
    unawaited(authentication.controller.close());
    await tester.pump();
  });
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const RencontreApp(),
    ),
  );
  await tester.pumpAndSettle();
  return TestHarness(container, authentication, backend);
}
