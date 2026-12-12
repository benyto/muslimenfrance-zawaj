import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers.dart';
import '../../core/network/app_failure.dart';
import '../discovery/discovery_controller.dart';
import '../messaging/messaging_controller.dart';
import 'photo_access_repository.dart';

final myPhotoAccessProvider =
    FutureProvider.autoDispose<List<PhotoAccessEntry>>((ref) async {
      final identity = ref.watch(authStateProvider).asData?.value;
      final profile = ref.watch(myProfileProvider).value;
      if (identity == null ||
          profile == null ||
          profile.userId != identity.id) {
        return [];
      }
      return ref.watch(photoAccessRepositoryProvider).entries();
    });

class PhotoAccessAction {
  const PhotoAccessAction({
    this.busy = false,
    this.error,
    this.completed = false,
  });
  final bool busy, completed;
  final AppFailure? error;
}

final photoAccessActionProvider = NotifierProvider.autoDispose
    .family<PhotoAccessActions, PhotoAccessAction, String>(
      PhotoAccessActions.new,
    );

class PhotoAccessActions extends Notifier<PhotoAccessAction> {
  PhotoAccessActions(this.peerId);
  final String peerId;
  int _generation = 0;
  @override
  PhotoAccessAction build() {
    _generation++;
    ref.watch(authStateProvider.select((value) => value.asData?.value?.id));
    return const PhotoAccessAction();
  }

  Future<bool> request() => _run(null);
  Future<bool> decide(bool grant) => _run(grant);
  Future<bool> _run(bool? grant) async {
    if (state.busy) return false;
    final userId = ref.read(authStateProvider).asData?.value?.id;
    final own = ref.read(myProfileProvider).value;
    if (userId == null ||
        own?.userId != userId ||
        own?.id == peerId ||
        (grant == null && own?.isApproved != true)) {
      return false;
    }
    final generation = _generation;
    state = const PhotoAccessAction(busy: true);
    try {
      final repository = ref.read(photoAccessRepositoryProvider);
      if (grant == null) {
        await repository.request(peerId);
      } else {
        await repository.setAccess(peerId, grant: grant);
      }
      if (!_active(generation, userId)) return false;
      _refreshPhotos();
      state = const PhotoAccessAction(completed: true);
      return true;
    } catch (error) {
      if (_active(generation, userId)) {
        // A timeout may follow a committed operation. Refresh before a manual
        // retry; never retry the write automatically or pretend it succeeded.
        _refreshPhotos();
        state = PhotoAccessAction(error: AppFailure.from(error));
      }
      return false;
    }
  }

  bool _active(int generation, String userId) =>
      ref.mounted &&
      generation == _generation &&
      ref.read(authStateProvider).asData?.value?.id == userId;
  void _refreshPhotos() {
    ref.invalidate(myPhotoAccessProvider);
    ref.invalidate(profileDetailProvider);
    ref.invalidate(photoUrlsProvider);
    ref.invalidate(discoveryProvider);
    ref.invalidate(conversationsProvider);
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
  }
}
