import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../app/providers.dart';
import '../../core/network/api_client.dart';
import '../../core/network/app_failure.dart';

const maxProfilePhotos = 10;
const maxPhotoBytes = 12 * 1024 * 1024;

class ProfilePhoto {
  const ProfilePhoto({
    required this.id,
    required this.storageKey,
    required this.status,
    required this.visibility,
  });
  factory ProfilePhoto.fromJson(Map<String, dynamic> json) => ProfilePhoto(
    id: json['id'] as String,
    storageKey: json['storage_key'] as String,
    status: json['moderation_status'] as String? ?? 'unknown',
    visibility: json['visibility'] as String? ?? 'private',
  );
  final String id, storageKey, status, visibility;
}

abstract interface class PhotoRepository {
  Future<List<ProfilePhoto>> photos(String profileId);
  Future<void> upload(Uint8List bytes, String filename);
  Future<void> delete(String id);
  Future<void> setVisibility(String id, String visibility);
}

final photoRepositoryProvider = Provider<PhotoRepository>(
  (ref) => throw StateError('Backend unavailable'),
);
final ownedPhotosProvider = FutureProvider.autoDispose
    .family<List<ProfilePhoto>, String>((ref, profileId) async {
      final identity = ref.watch(authStateProvider).asData?.value;
      if (identity == null) return [];
      return ref.watch(photoRepositoryProvider).photos(profileId);
    });

class SupabasePhotoRepository implements PhotoRepository {
  SupabasePhotoRepository(this.client, this.api);
  final SupabaseClient client;
  final ApiClient api;
  @override
  Future<List<ProfilePhoto>> photos(String profileId) async {
    final rows = await client
        .from('profile_photos')
        .select('id,storage_key,moderation_status,visibility')
        .eq('profile_id', profileId)
        .order('position', ascending: true);
    return rows.map(ProfilePhoto.fromJson).toList();
  }

  @override
  Future<void> upload(Uint8List bytes, String filename) async {
    if (bytes.length > maxPhotoBytes) {
      throw const AppFailure(FailureKind.photoTooLarge);
    }
    await api.upload('/photos', bytes, filename);
  }

  @override
  Future<void> delete(String id) async {
    await api.delete('/photos/${Uri.encodeComponent(id)}');
  }

  @override
  Future<void> setVisibility(String id, String visibility) async {
    if (visibility != 'public' && visibility != 'private') {
      throw ArgumentError.value(visibility);
    }
    await client
        .from('profile_photos')
        .update({'visibility': visibility})
        .eq('id', id);
  }
}
