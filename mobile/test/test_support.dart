import 'package:rencontre/features/settings/account_repository.dart';
import 'package:rencontre/features/settings/account_export.dart';
import 'package:rencontre/features/relationships/relationship_repository.dart';
import 'package:rencontre/features/photos/photo_access_repository.dart';
import 'package:rencontre/features/messaging/messaging_repository.dart';
import 'package:rencontre/features/messaging/message_models.dart';
import 'dart:async';
import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';
import 'package:rencontre/features/photos/photo_repository.dart';
import 'package:rencontre/features/photos/photo_picker.dart';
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
      origins: ['FR', 'MA'],
    ),
  ];
  ProfileEdit? saved;
  List<String> ownerPhotos = [];
  @override
  Future<List<String>> ownPhotoKeys(String profileId) async => ownerPhotos;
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

class FakePhotos implements PhotoRepository {
  List<ProfilePhoto> items = [];
  final uploads = <String>[];
  final deletions = <String>[];
  final visibilityChanges = <(String, String)>[];
  Object? failure;
  @override
  Future<List<ProfilePhoto>> photos(String profileId) async => items;
  @override
  Future<void> upload(Uint8List bytes, String filename) async {
    if (failure != null) throw failure!;
    uploads.add(filename);
    items = [
      ...items,
      const ProfilePhoto(
        id: 'uploaded',
        storageKey: 'profile-1/uploaded',
        status: 'pending',
        visibility: 'private',
      ),
    ];
  }

  @override
  Future<void> delete(String id) async {
    if (failure != null) throw failure!;
    deletions.add(id);
    items = items.where((photo) => photo.id != id).toList();
  }

  @override
  Future<void> setVisibility(String id, String visibility) async {
    if (failure != null) throw failure!;
    visibilityChanges.add((id, visibility));
    items = items
        .map(
          (photo) => photo.id == id
              ? ProfilePhoto(
                  id: id,
                  storageKey: photo.storageKey,
                  status: photo.status,
                  visibility: visibility,
                )
              : photo,
        )
        .toList();
  }
}

class FakePhotoPicker implements PhotoPicker {
  XFile? selection;
  XFile? recoveredFile;
  final sources = <bool>[];
  @override
  Future<XFile?> pick(String profileId, {required bool camera}) async {
    sources.add(camera);
    return selection;
  }

  @override
  Future<XFile?> recovered(String profileId) async {
    final file = recoveredFile;
    recoveredFile = null;
    return file;
  }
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
  FakePhotos? photos,
  PhotoAccessRepository? photoAccess,
  RelationshipRepository? relationships,
  AccountRepository? account,
  AccountExport? exporter,
  MessagingRepository? messaging,
  FakePhotoPicker? photoPicker,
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
      accountRepositoryProvider.overrideWithValue(account ?? FakeAccount()),
      accountExportProvider.overrideWithValue(exporter ?? FakeExport()),
      configProvider.overrideWithValue(const AppConfig(resendSeconds: 60)),
      preferencesRepositoryProvider.overrideWithValue(repository),
      catalogProvider.overrideWithValue(catalog),
      authRepositoryProvider.overrideWithValue(authentication),
      memberRepositoryProvider.overrideWithValue(backend),
      messagingRepositoryProvider.overrideWithValue(
        messaging ?? FakeMessaging(),
      ),
      relationshipRepositoryProvider.overrideWithValue(
        relationships ?? FakeRelationships(),
      ),
      photoAccessRepositoryProvider.overrideWithValue(
        photoAccess ?? FakePhotoAccess(),
      ),
      photoRepositoryProvider.overrideWithValue(photos ?? FakePhotos()),
      photoPickerProvider.overrideWithValue(photoPicker ?? FakePhotoPicker()),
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

class FakeMessaging implements MessagingRepository {
  List<ConversationSummary> inbox = [];
  List<ChatMessage> history = [];
  String? conversationId;
  final sent = <String>[];
  final readIds = <String>[];
  final cursors = <ChatMessage?>[];
  final inboxChanges = StreamController<MessageChange>.broadcast();
  final threadChanges = StreamController<MessageChange>.broadcast();
  Object? sendError;
  Completer<void>? sendGate;
  int sendAttempts = 0;
  int historyReads = 0;
  int subscriptions = 0;
  @override
  Future<List<ConversationSummary>> conversations() async => inbox;
  @override
  Future<String?> conversationWith(String myId, String peerId) async =>
      conversationId;
  @override
  Future<List<ChatMessage>> messages(String id, {ChatMessage? before}) async {
    historyReads++;
    cursors.add(before);
    final rows = mergeMessages([], history).where(
      (m) =>
          before == null ||
          m.createdAt.isBefore(before.createdAt) ||
          (m.createdAt == before.createdAt && m.id.compareTo(before.id) < 0),
    );
    return rows.take(messagePageSize).toList();
  }

  @override
  Future<ChatMessage> send(String peerId, String content) async {
    sendAttempts++;
    await sendGate?.future;
    if (sendError != null) throw sendError!;
    sent.add(content);
    conversationId ??= 'conversation-1';
    final message = ChatMessage(
      id: 'sent-${sent.length}',
      conversationId: conversationId!,
      senderId: 'profile-1',
      recipientId: peerId,
      content: content,
      createdAt: DateTime.utc(2026, 12, 6, 12, sent.length),
    );
    history.add(message);
    threadChanges.add(MessageChange(message: message));
    return message;
  }

  @override
  Future<void> markRead(String id, String myId, List<String> ids) async {
    readIds.addAll(ids);
    history = history.map((m) => ids.contains(m.id) ? m.read() : m).toList();
  }

  @override
  Stream<MessageChange> watchInbox(String myId) => inboxChanges.stream;
  @override
  Stream<MessageChange> watchConversation(String id) {
    subscriptions++;
    return threadChanges.stream;
  }

  Future<void> close() async {
    await inboxChanges.close();
    await threadChanges.close();
  }
}

class FakePhotoAccess implements PhotoAccessRepository {
  List<PhotoAccessEntry> rows = [];
  final requests = <String>[];
  final decisions = <(String, bool)>[];
  Object? failure;
  Completer<void>? gate;
  @override
  Future<List<PhotoAccessEntry>> entries() async => rows;
  @override
  Future<void> request(String ownerId) async {
    requests.add(ownerId);
    await gate?.future;
    if (failure != null) throw failure!;
  }

  @override
  Future<void> setAccess(String viewerId, {required bool grant}) async {
    decisions.add((viewerId, grant));
    await gate?.future;
    if (failure != null) throw failure!;
    if (grant && !rows.any((row) => row.viewerId == viewerId)) {
      rows = [
        ...rows,
        PhotoAccessEntry(
          viewerId: viewerId,
          nickname: 'Yasmine',
          status: 'granted',
        ),
      ];
      return;
    }
    rows = [
      for (final row in rows)
        if (row.viewerId != viewerId)
          row
        else if (grant)
          PhotoAccessEntry(
            viewerId: row.viewerId,
            nickname: row.nickname,
            status: 'granted',
            photoKey: row.photoKey,
          ),
    ];
  }
}

class FakeRelationships implements RelationshipRepository {
  List<SavedProfile> saved = [], hidden = [];
  final writes = <(String, String, String, bool)>[];
  final reports = <(String, String, String, String)>[];
  Object? failure;
  @override
  Future<List<SavedProfile>> favorites() async => List.of(saved);
  @override
  Future<List<SavedProfile>> ignored() async => List.of(hidden);
  @override
  Future<void> favorite(String ownId, String peerId, bool value) async {
    writes.add(('favorite', ownId, peerId, value));
    if (failure != null) throw failure!;
    saved.removeWhere((r) => r.id == peerId);
    if (value) saved.add(SavedProfile(peerId, 'Yasmine'));
  }

  @override
  Future<void> ignore(String ownId, String peerId, bool value) async {
    writes.add(('ignore', ownId, peerId, value));
    if (failure != null) throw failure!;
    hidden.removeWhere((r) => r.id == peerId);
    if (value) hidden.add(SavedProfile(peerId, 'Yasmine'));
  }

  @override
  Future<void> report(
    String type,
    String id,
    String reason,
    String description,
  ) async {
    reports.add((type, id, reason, description));
    if (failure != null) throw failure!;
  }
}

class FakeAccount implements AccountRepository {
  MemberSettings value = const MemberSettings();
  final writes = <Map<String, Object?>>[];
  int exports = 0, deletions = 0;
  Object? failure;
  Completer<void>? gate;
  @override
  Future<MemberSettings> settings(String userId) async => value;
  @override
  Future<void> save(
    String userId, {
    bool? online,
    bool? email,
    int? cooldown,
  }) async {
    writes.add({
      'userId': userId,
      'online': online,
      'email': email,
      'cooldown': cooldown,
    });
    if (failure != null) throw failure!;
    value = MemberSettings(
      online: online ?? value.online,
      email: email ?? value.email,
      cooldown: cooldown ?? value.cooldown,
    );
  }

  @override
  Future<Map<String, dynamic>> export() async {
    exports++;
    if (gate != null) await gate!.future;
    if (failure != null) throw failure!;
    return {
      'exportedAt': '2026-12-12T12:00:00Z',
      'account': {'id': 'user-1'},
    };
  }

  @override
  Future<void> delete() async {
    deletions++;
    if (gate != null) await gate!.future;
    if (failure != null) throw failure!;
  }
}

class FakeExport implements AccountExport {
  final shared = <Map<String, dynamic>>[];
  int clears = 0;
  @override
  Future<void> share(Map<String, dynamic> data, Rect origin) async {
    shared.add(data);
  }

  @override
  Future<void> clear() async {
    clears++;
  }
}
