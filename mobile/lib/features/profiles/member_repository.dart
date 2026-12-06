import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/network/api_client.dart';
import '../../core/network/app_failure.dart';
import 'profile_models.dart';
import '../../core/validation/input_validation.dart';

abstract interface class MemberRepository {
  Future<MemberProfile?> myProfile(String userId);
  Future<void> saveProfile(
    String userId,
    ProfileEdit input, {
    required bool recordConsent,
    required String consentVersion,
  });
  Future<List<DiscoveryProfile>> discover(
    DiscoveryFilter filter, {
    int offset = 0,
  });
  Future<List<String>> ownPhotoKeys(String profileId);
  Future<List<Commune>> searchCommunes(String query);
  Future<ProfileDetail> profileDetail(String id);
  Future<Map<String, String>> signPhotos(
    List<String> keys, {
    String variant = 'thumb',
  });
}

class SupabaseMemberRepository implements MemberRepository {
  SupabaseMemberRepository(this.client, this.api);
  final SupabaseClient client;
  final ApiClient api;
  String? _verifiedUser;
  @override
  Future<MemberProfile?> myProfile(String userId) async {
    // Prove the existing bearer-authenticated API contract once per identity.
    if (_verifiedUser != userId) {
      final identity = await api.get('/health/me');
      if (identity['userId'] != userId) {
        throw const AppFailure(FailureKind.unauthorized);
      }
      _verifiedUser = userId;
    }
    final row = await client
        .from('profiles')
        .select(
          '*,commune:communes_fr(code_insee,nom_standard,code_postal,dep_nom)',
        )
        .eq('user_id', userId)
        .maybeSingle();
    return row == null ? null : MemberProfile.fromJson(row);
  }

  @override
  Future<void> saveProfile(
    String userId,
    ProfileEdit input, {
    required bool recordConsent,
    required String consentVersion,
  }) async {
    await client
        .from('profiles')
        .upsert(input.toRow(userId), onConflict: 'user_id');
    try {
      if (recordConsent) {
        await client.rpc(
          'record_special_category_consent',
          params: {'p_version': consentVersion},
        );
      }
      await client.rpc(
        'submit_profile_texts',
        params: {
          'p_bio': input.bio.trim(),
          'p_looking_for': input.lookingFor.trim(),
        },
      );
    } catch (_) {
      throw const AppFailure(FailureKind.partialSave);
    }
  }

  @override
  Future<List<DiscoveryProfile>> discover(
    DiscoveryFilter filter, {
    int offset = 0,
  }) async {
    final data = await client.rpc(
      'search_profiles',
      params: filter.toRpc(offset: offset),
    );
    return (data as List)
        .map(
          (row) =>
              DiscoveryProfile.fromJson(Map<String, dynamic>.from(row as Map)),
        )
        .toList();
  }

  @override
  Future<List<String>> ownPhotoKeys(String profileId) async {
    final rows = await client
        .from('profile_photos')
        .select('storage_key')
        .eq('profile_id', profileId)
        .order('position', ascending: true);
    return rows.map((row) => row['storage_key']).whereType<String>().toList();
  }

  @override
  Future<List<Commune>> searchCommunes(String query) async {
    final term = normalizeCommuneQuery(query);
    if (term.length < 2) return [];
    final rows = await client
        .from('communes_fr')
        .select('code_insee,nom_standard,code_postal,dep_nom')
        .ilike('nom_sans_accent', '%$term%')
        .order('population', ascending: false, nullsFirst: false)
        .limit(20);
    return rows.map(Commune.fromJson).toList();
  }

  @override
  Future<ProfileDetail> profileDetail(String id) async {
    final data = await client.rpc(
      'get_profile_detail',
      params: {'p_profile_id': id},
    );
    final rows = data as List;
    if (rows.isEmpty) throw const AppFailure(FailureKind.notFound);
    return ProfileDetail.fromJson(
      Map<String, dynamic>.from(rows.single as Map),
    );
  }

  @override
  Future<Map<String, String>> signPhotos(
    List<String> keys, {
    String variant = 'thumb',
  }) async {
    if (keys.isEmpty) return {};
    if (variant != 'thumb' && variant != 'display') {
      throw ArgumentError.value(variant);
    }
    final urls = await client.storage
        .from('profile-photos')
        .createSignedUrlsResult(
          keys.toSet().map((key) => '$key/$variant.webp').toList(),
          600,
        );
    return {
      for (final entry in urls.whereType<SignedUrlSuccess>())
        entry.path: entry.signedUrl,
    };
  }
}
