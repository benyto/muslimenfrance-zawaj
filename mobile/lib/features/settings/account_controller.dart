import 'dart:ui';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers.dart';
import '../../core/network/app_failure.dart';
import '../discovery/discovery_controller.dart';
import '../messaging/messaging_controller.dart';
import 'account_repository.dart';
import 'account_export.dart';

final memberSettingsProvider = FutureProvider.autoDispose<MemberSettings?>((
  ref,
) async {
  final userId = ref.watch(
    authStateProvider.select((v) => v.asData?.value?.id),
  );
  final own = await ref.watch(myProfileProvider.future);
  if (userId == null || own?.userId != userId) return null;
  return ref.watch(accountRepositoryProvider).settings(userId);
});

class AccountAction {
  const AccountAction({this.operation, this.error, this.deleted = false});
  final String? operation;
  final AppFailure? error;
  final bool deleted;
  bool get busy => operation != null;
}

final accountActionProvider = NotifierProvider<AccountActions, AccountAction>(
  AccountActions.new,
);

class AccountActions extends Notifier<AccountAction> {
  int _generation = 0;
  @override
  AccountAction build() {
    _generation++;
    ref.watch(authStateProvider.select((v) => v.asData?.value?.id));
    return const AccountAction();
  }

  Future<bool> save({bool? online, bool? email, int? cooldown}) =>
      _run('save', (userId) async {
        await ref
            .read(accountRepositoryProvider)
            .save(userId, online: online, email: email, cooldown: cooldown);
        if (!ref.mounted) return;
        ref.invalidate(memberSettingsProvider);
        ref.invalidate(discoveryProvider);
        ref.invalidate(profileDetailProvider);
        ref.invalidate(conversationsProvider);
      });
  Future<bool> export(Rect origin) => _run('export', (userId) async {
    final data = await ref.read(accountRepositoryProvider).export();
    if (!_sameUser(userId)) return;
    await ref.read(accountExportProvider).share(data, origin);
  });
  Future<bool> delete() => _run('delete', (userId) async {
    if (!state.deleted) await ref.read(accountRepositoryProvider).delete();
    if (!_sameUser(userId)) return;
    state = const AccountAction(operation: 'delete', deleted: true);
    try {
      await ref.read(accountExportProvider).clear();
    } catch (_) {}
    // A confirmed deletion must still clear local auth if logout's remote
    // revocation fails; Supabase removes its local session before that request.
    try {
      await ref.read(authRepositoryProvider).signOut();
    } catch (e) {
      if (_sameUser(userId)) rethrow;
    }
  });
  bool _sameUser(String userId) =>
      ref.mounted && ref.read(authStateProvider).asData?.value?.id == userId;
  Future<bool> _run(
    String operation,
    Future<void> Function(String) action,
  ) async {
    if (state.busy) return false;
    final userId = ref.read(authStateProvider).asData?.value?.id;
    if (userId == null) return false;
    final generation = _generation;
    state = AccountAction(operation: operation, deleted: state.deleted);
    try {
      await action(userId);
      if (!_sameUser(userId) || _generation != generation) {
        return operation == 'delete' &&
            ref.mounted &&
            ref.read(authStateProvider).asData?.value == null;
      }
      state = AccountAction(deleted: state.deleted);
      return true;
    } catch (e) {
      if (_sameUser(userId) && _generation == generation) {
        if (operation == 'save') ref.invalidate(memberSettingsProvider);
        state = AccountAction(
          error: AppFailure.from(e),
          deleted: state.deleted,
        );
      }
      return false;
    }
  }
}
