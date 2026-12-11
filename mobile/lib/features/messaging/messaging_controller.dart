import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers.dart';
import '../../core/network/app_failure.dart';
import 'message_models.dart';
import 'message_notifications.dart';
import 'messaging_repository.dart';

final conversationsProvider =
    AsyncNotifierProvider.autoDispose<
      ConversationsController,
      List<ConversationSummary>
    >(ConversationsController.new);

class ConversationsController extends AsyncNotifier<List<ConversationSummary>> {
  int _generation = 0;
  bool _refreshing = false, _again = false;
  @override
  Future<List<ConversationSummary>> build() async {
    final generation = ++_generation;
    final identity = ref.watch(authStateProvider).asData?.value;
    if (identity == null) return [];
    final profile = await ref.watch(myProfileProvider.future);
    if (!ref.mounted ||
        generation != _generation ||
        profile?.isApproved != true ||
        profile?.userId != identity.id) {
      return [];
    }
    final repository = ref.watch(messagingRepositoryProvider);
    final rows = await repository.conversations();
    if (!ref.mounted || generation != _generation) return [];
    final subscription = repository.watchInbox(profile!.id).listen((change) {
      if (!ref.mounted || generation != _generation) return;
      unawaited(refresh());
      if (change.isInsert && change.message != null) {
        unawaited(
          ref.read(messageAlertsProvider.notifier).incoming(change.message!),
        );
      }
    }, onError: (Object _) => unawaited(refresh()));
    ref.onDispose(subscription.cancel);
    return rows;
  }

  Future<void> refresh() async {
    if (!ref.mounted ||
        ref.read(myProfileProvider).value?.isApproved != true ||
        ref.read(myProfileProvider).value?.userId !=
            ref.read(authStateProvider).asData?.value?.id) {
      return;
    }
    if (_refreshing) {
      _again = true;
      return;
    }
    final generation = _generation;
    _refreshing = true;
    try {
      do {
        _again = false;
        final rows = await ref
            .read(messagingRepositoryProvider)
            .conversations();
        if (!ref.mounted || generation != _generation) return;
        state = AsyncData(rows);
      } while (_again);
    } catch (error, stack) {
      if (ref.mounted && generation == _generation) {
        state = AsyncError(error, stack);
      }
    } finally {
      _refreshing = false;
    }
  }
}

class ThreadState {
  const ThreadState({
    this.conversationId,
    this.messages = const [],
    this.loading = true,
    this.hasMore = false,
    this.loadingMore = false,
    this.sending = false,
    this.error,
    this.before,
  });
  final String? conversationId;
  // Newest first for a reversed list, stable when older pages are appended.
  final List<ChatMessage> messages;
  final bool loading, hasMore, loadingMore, sending;
  final AppFailure? error;
  final ChatMessage? before;
  ThreadState copyWith({
    String? conversationId,
    List<ChatMessage>? messages,
    bool? loading,
    bool? hasMore,
    bool? loadingMore,
    bool? sending,
    AppFailure? error,
    bool clearError = false,
    ChatMessage? before,
  }) => ThreadState(
    conversationId: conversationId ?? this.conversationId,
    messages: messages ?? this.messages,
    loading: loading ?? this.loading,
    hasMore: hasMore ?? this.hasMore,
    loadingMore: loadingMore ?? this.loadingMore,
    sending: sending ?? this.sending,
    error: error ?? (clearError ? null : this.error),
    before: before ?? this.before,
  );
}

final threadProvider = NotifierProvider.autoDispose
    .family<ThreadController, ThreadState, String>(ThreadController.new);

class ThreadController extends Notifier<ThreadState> {
  ThreadController(this.peerId);
  final String peerId;
  int _generation = 0, _historyVersion = 0;
  bool _sendInFlight = false;
  Object? _sendTicket;
  AppFailure? _sendFailure;
  String? _myId, _userId;
  StreamSubscription<MessageChange>? _subscription;
  Timer? _resyncTimer;
  bool _refreshing = false, _needsRefresh = false, _reading = false;
  final _pending = <ChatMessage>[];
  @override
  ThreadState build() {
    final generation = ++_generation;
    final identity = ref.watch(authStateProvider).asData?.value;
    final profile = ref.watch(myProfileProvider).value;
    final repository = ref.watch(messagingRepositoryProvider);
    if (_userId != identity?.id) {
      _sendTicket = null;
      _sendInFlight = false;
      _sendFailure = null;
    }
    _myId = profile?.id;
    _userId = identity?.id;
    _subscription = null;
    _pending.clear();
    _historyVersion++;
    _refreshing = _needsRefresh = _reading = false;
    ref.onDispose(() {
      _subscription?.cancel();
      _resyncTimer?.cancel();
    });
    if (identity != null &&
        profile?.isApproved == true &&
        profile!.id != peerId &&
        profile.userId == identity.id) {
      Future.microtask(() => _open(repository, profile.id, generation));
      return ThreadState(sending: _sendInFlight);
    }
    return const ThreadState(
      loading: false,
      error: AppFailure(FailureKind.messagingForbidden),
    );
  }

  bool _active(int generation) =>
      ref.mounted &&
      generation == _generation &&
      ref.read(authStateProvider).asData?.value?.id == _userId &&
      ref.read(myProfileProvider).value?.userId == _userId;
  void _listen(MessagingRepository repository, String id, int generation) {
    _subscription?.cancel();
    _subscription = repository
        .watchConversation(id)
        .listen(
          (change) {
            if (!_active(generation)) return;
            if (change.resync) {
              _resyncTimer?.cancel();
              _resyncTimer = Timer(
                const Duration(milliseconds: 200),
                () => unawaited(refresh()),
              );
            }
            final message = change.message;
            if (message == null || message.conversationId != id) return;
            if (state.loading || _refreshing) _pending.add(message);
            if (!state.loading) {
              state = state.copyWith(
                messages: mergeMessages(state.messages, [message]),
              );
            }
          },
          onError: (Object _) {
            if (_active(generation)) unawaited(refresh());
          },
        );
  }

  Future<void> _open(
    MessagingRepository repository,
    String myId,
    int generation,
  ) async {
    if (!_active(generation)) return;
    try {
      final id = await repository.conversationWith(myId, peerId);
      if (!_active(generation)) return;
      if (id == null) {
        state = ThreadState(
          loading: false,
          sending: _sendInFlight,
          error: _sendFailure,
        );
        _subscription ??= repository
            .watchInbox(myId)
            .listen(
              (change) {
                if (!_active(generation)) return;
                if (change.resync ||
                    change.message?.senderId == peerId ||
                    change.message?.recipientId == peerId) {
                  unawaited(refresh());
                }
              },
              onError: (Object _) {
                if (_active(generation)) unawaited(refresh());
              },
            );
        return;
      }
      state = state.copyWith(conversationId: id);
      _listen(repository, id, generation);
      final rows = await repository.messages(id);
      if (!_active(generation)) return;
      state = ThreadState(
        conversationId: id,
        messages: mergeMessages(rows, _pending),
        loading: false,
        sending: _sendInFlight,
        error: _sendFailure,
        hasMore: rows.length == messagePageSize,
        before: rows.isEmpty ? null : rows.last,
      );
      _pending.clear();
      if (_needsRefresh) unawaited(refresh());
    } catch (error) {
      if (_active(generation)) {
        state = state.copyWith(loading: false, error: AppFailure.from(error));
      }
    }
  }

  // Reconnect reloads the newest bounded page, avoiding a hidden gap after a
  // long disconnect. Older history remains available through the normal cursor.
  Future<void> refresh() async {
    if (!ref.mounted ||
        _myId == null ||
        ref.read(myProfileProvider).value?.isApproved != true ||
        ref.read(myProfileProvider).value?.userId !=
            ref.read(authStateProvider).asData?.value?.id) {
      return;
    }
    if (state.loading || _refreshing) {
      _needsRefresh = true;
      return;
    }
    if (state.conversationId == null) {
      state = state.copyWith(loading: true);
      await _open(ref.read(messagingRepositoryProvider), _myId!, _generation);
      return;
    }
    final generation = _generation;
    final id = state.conversationId!;
    _refreshing = true;
    _historyVersion++;
    _needsRefresh = false;
    try {
      final rows = await ref.read(messagingRepositoryProvider).messages(id);
      if (!_active(generation)) return;
      state = ThreadState(
        conversationId: id,
        messages: mergeMessages(rows, _pending),
        loading: false,
        sending: _sendInFlight,
        error: _sendFailure,
        hasMore: rows.length == messagePageSize,
        before: rows.isEmpty ? null : rows.last,
      );
      _pending.clear();
    } catch (error) {
      if (_active(generation)) {
        state = state.copyWith(error: AppFailure.from(error));
      }
    } finally {
      _refreshing = false;
      if (_active(generation) && _needsRefresh) unawaited(refresh());
    }
  }

  Future<void> loadMore() async {
    if (!ref.mounted ||
        state.loading ||
        state.loadingMore ||
        !state.hasMore ||
        _refreshing) {
      return;
    }
    final generation = _generation;
    final historyVersion = _historyVersion;
    final cursor = state.before;
    state = state.copyWith(loadingMore: true, clearError: true);
    try {
      final rows = await ref
          .read(messagingRepositoryProvider)
          .messages(state.conversationId!, before: cursor);
      if (!_active(generation) || historyVersion != _historyVersion) return;
      state = state.copyWith(
        messages: mergeMessages(state.messages, rows),
        loadingMore: false,
        hasMore: rows.length == messagePageSize,
        before: rows.isEmpty ? cursor : rows.last,
      );
    } catch (error) {
      if (_active(generation)) {
        state = state.copyWith(
          loadingMore: false,
          error: AppFailure.from(error),
        );
      }
    }
  }

  Future<bool> send(String draft) async {
    if (!ref.mounted ||
        _sendInFlight ||
        state.sending ||
        state.loading ||
        _myId == null ||
        _myId == peerId ||
        ref.read(myProfileProvider).value?.isApproved != true ||
        ref.read(myProfileProvider).value?.userId !=
            ref.read(authStateProvider).asData?.value?.id) {
      return false;
    }
    final content = draft.trim();
    if (content.isEmpty || content.length > 1000) {
      state = state.copyWith(
        error: const AppFailure(FailureKind.invalidMessage),
      );
      return false;
    }
    final generation = _generation;
    _sendInFlight = true;
    final ticket = Object();
    _sendTicket = ticket;
    _sendFailure = null;
    final senderId = _myId;
    final senderUserId = _userId;
    state = state.copyWith(sending: true, clearError: true);
    try {
      final repository = ref.read(messagingRepositoryProvider);
      final message = await repository.send(peerId, content);
      if (!ref.mounted ||
          senderId != _myId ||
          senderUserId != ref.read(authStateProvider).asData?.value?.id ||
          senderUserId != ref.read(myProfileProvider).value?.userId) {
        return false;
      }
      if (state.conversationId == null) {
        _listen(repository, message.conversationId, _generation);
      }
      if (_refreshing) _pending.add(message);
      state = state.copyWith(
        conversationId: message.conversationId,
        messages: mergeMessages(state.messages, [message]),
        sending: false,
      );
      unawaited(ref.read(conversationsProvider.notifier).refresh());
      return true;
    } catch (error) {
      if (_active(generation)) {
        _sendFailure = AppFailure.from(error);
        state = state.copyWith(sending: false, error: _sendFailure);
        // A lost response may follow a committed send. Reconcile history;
        // never retry the write automatically or clear the user's draft.
        if (AppFailure.from(error).kind == FailureKind.network) {
          unawaited(refresh());
        }
      }
      return false;
    } finally {
      if (identical(_sendTicket, ticket)) {
        _sendInFlight = false;
        if (ref.mounted && state.sending) {
          state = state.copyWith(sending: false);
        }
      }
    }
  }

  Future<void> markVisibleRead(List<String> ids) async {
    if (!ref.mounted ||
        _reading ||
        state.loading ||
        state.conversationId == null ||
        _myId == null ||
        ids.isEmpty) {
      return;
    }
    final allowed = state.messages
        .where((m) => ids.contains(m.id) && m.recipientId == _myId && !m.isRead)
        .map((m) => m.id)
        .toList();
    if (allowed.isEmpty) return;
    final generation = _generation;
    _reading = true;
    try {
      await ref
          .read(messagingRepositoryProvider)
          .markRead(state.conversationId!, _myId!, allowed);
      if (!_active(generation)) return;
      final updated = state.messages
          .map((m) => allowed.contains(m.id) ? m.read() : m)
          .toList();
      if (_refreshing) {
        _pending.addAll(updated.where((m) => allowed.contains(m.id)));
      }
      state = state.copyWith(messages: updated);
      unawaited(ref.read(conversationsProvider.notifier).refresh());
    } catch (error) {
      if (_active(generation)) {
        state = state.copyWith(error: AppFailure.from(error));
      }
    } finally {
      if (_active(generation)) _reading = false;
    }
  }
}
