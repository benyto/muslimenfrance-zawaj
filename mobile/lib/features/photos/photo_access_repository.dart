import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/network/app_failure.dart';

class PhotoAccessEntry {
  const PhotoAccessEntry({
    required this.viewerId,
    required this.nickname,
    required this.status,
    this.photoKey,
  });
  factory PhotoAccessEntry.fromJson(Map<String, dynamic> row) =>
      PhotoAccessEntry(
        viewerId: row['viewer_profile_id'] as String,
        nickname: row['nickname'] as String? ?? '',
        status: row['status'] as String,
        photoKey: row['photo_key'] as String?,
      );
  final String viewerId, nickname, status;
  final String? photoKey;
}

abstract interface class PhotoAccessRepository {
  Future<List<PhotoAccessEntry>> entries();
  Future<void> request(String ownerId);
  Future<void> setAccess(String viewerId, {required bool grant});
}

final photoAccessRepositoryProvider = Provider<PhotoAccessRepository>(
  (ref) => throw const AppFailure(FailureKind.unavailable),
);

class SupabasePhotoAccessRepository implements PhotoAccessRepository {
  SupabasePhotoAccessRepository(this.client);
  final SupabaseClient client;
  @override
  Future<List<PhotoAccessEntry>> entries() async {
    final rows = await client.rpc('get_my_photo_access');
    return (rows as List)
        .map(
          (row) =>
              PhotoAccessEntry.fromJson(Map<String, dynamic>.from(row as Map)),
        )
        .where((row) => row.status == 'pending' || row.status == 'granted')
        .toList();
  }

  @override
  Future<void> request(String ownerId) async => await client.rpc(
    'request_photo_access',
    params: {'p_owner_profile_id': ownerId},
  );
  @override
  Future<void> setAccess(String viewerId, {required bool grant}) async =>
      await client.rpc(
        'set_photo_access',
        params: {'p_viewer_profile_id': viewerId, 'p_grant': grant},
      );
}
