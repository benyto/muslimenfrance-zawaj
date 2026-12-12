import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers.dart';
import '../../core/network/app_failure.dart';
import '../discovery/discovery_controller.dart';
import '../messaging/messaging_controller.dart';
import '../photos/photo_access_controller.dart';
import 'relationship_repository.dart';

final savedProfilesProvider = FutureProvider.autoDispose
    .family<List<SavedProfile>, bool>((ref, ignored) async {
      final userId = ref.watch(
        authStateProvider.select((v) => v.asData?.value?.id),
      );
      final own = await ref.watch(myProfileProvider.future);
      if (userId == null || own?.userId != userId || own?.isApproved != true) {
        return [];
      }
      final repo = ref.watch(relationshipRepositoryProvider);
      return ignored ? repo.ignored() : repo.favorites();
    });

class RelationshipAction {
  const RelationshipAction({this.busy = false, this.error});
  final bool busy;
  final AppFailure? error;
}

final relationshipActionProvider = NotifierProvider.autoDispose
    .family<RelationshipActions, RelationshipAction, String>(
      RelationshipActions.new,
    );

class RelationshipActions extends Notifier<RelationshipAction> {
  RelationshipActions(this.peerId);
  final String peerId;
  int _generation = 0;
  @override
  RelationshipAction build() {
    _generation++;
    ref.watch(authStateProvider.select((v) => v.asData?.value?.id));
    return const RelationshipAction();
  }

  Future<bool> set({required bool ignored, required bool value}) async {
    if (state.busy) return false;
    final userId = ref.read(authStateProvider).asData?.value?.id;
    final own = ref.read(myProfileProvider).value;
    if (userId == null ||
        own?.userId != userId ||
        own?.isApproved != true ||
        own?.id == peerId) {
      return false;
    }
    final generation = _generation;
    bool active() =>
        ref.mounted &&
        generation == _generation &&
        ref.read(authStateProvider).asData?.value?.id == userId;
    state = const RelationshipAction(busy: true);
    try {
      final repo = ref.read(relationshipRepositoryProvider);
      if (ignored) {
        await repo.ignore(own!.id, peerId, value);
      } else {
        await repo.favorite(own!.id, peerId, value);
      }
      if (!active()) return false;
      _refresh(ignored);
      state = const RelationshipAction();
      return true;
    } catch (e) {
      if (active()) {
        _refresh(ignored);
        state = RelationshipAction(error: AppFailure.from(e));
      }
      return false;
    }
  }

  void _refresh(bool ignored) {
    ref.invalidate(savedProfilesProvider);
    if (ignored) {
      ref.invalidate(discoveryProvider);
      ref.invalidate(conversationsProvider);
      ref.invalidate(threadProvider(peerId));
      ref.invalidate(myPhotoAccessProvider);
    }
  }
}
