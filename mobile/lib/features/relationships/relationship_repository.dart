import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/network/api_client.dart';

class SavedProfile {
  const SavedProfile(this.id, this.nickname, {this.city, this.photoKey});
  final String? city, photoKey;
  final String id, nickname;
}

abstract interface class RelationshipRepository {
  Future<List<SavedProfile>> favorites();
  Future<List<SavedProfile>> ignored();
  Future<void> favorite(String ownId, String peerId, bool value);
  Future<void> ignore(String ownId, String peerId, bool value);
  Future<void> report(
    String type,
    String id,
    String reason,
    String description,
  );
}

final relationshipRepositoryProvider = Provider<RelationshipRepository>(
  (ref) => throw StateError('Backend unavailable'),
);

class SupabaseRelationshipRepository implements RelationshipRepository {
  SupabaseRelationshipRepository(this.client, this.api);
  final SupabaseClient client;
  final ApiClient api;
  @override
  Future<List<SavedProfile>> favorites() =>
      _list('get_my_favorites', 'favorited_profile_id');
  @override
  Future<List<SavedProfile>> ignored() =>
      _list('get_my_ignored_profiles', 'ignored_profile_id');
  Future<List<SavedProfile>> _list(String rpc, String idKey) async {
    final rows = await client.rpc(rpc) as List;
    return rows
        .map(
          (r) => SavedProfile(
            r[idKey] as String,
            r['nickname'] as String? ?? '',
            city: r['commune_nom'] as String?,
            photoKey: r['photo_key'] as String?,
          ),
        )
        .toList();
  }

  @override
  Future<void> favorite(String ownId, String peerId, bool value) => _set(
    'profile_favorites',
    'profile_id',
    'favorited_profile_id',
    ownId,
    peerId,
    value,
  );
  @override
  Future<void> ignore(String ownId, String peerId, bool value) => _set(
    'profile_ignores',
    'ignorer_profile_id',
    'ignored_profile_id',
    ownId,
    peerId,
    value,
  );
  Future<void> _set(
    String table,
    String ownerKey,
    String peerKey,
    String ownId,
    String peerId,
    bool value,
  ) async {
    if (value) {
      await client
          .from(table)
          .upsert(
            {ownerKey: ownId, peerKey: peerId},
            onConflict: '$ownerKey,$peerKey',
            ignoreDuplicates: true,
          );
    } else {
      await client.from(table).delete().eq(ownerKey, ownId).eq(peerKey, peerId);
    }
  }

  @override
  Future<void> report(
    String type,
    String id,
    String reason,
    String description,
  ) async {
    await api.post('/reports', {
      'contentType': type,
      'contentId': id,
      'reason': reason,
      'description': description.trim(),
    });
  }
}
