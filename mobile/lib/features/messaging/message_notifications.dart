import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../core/widgets/common.dart';
import 'message_models.dart';
import 'messaging_controller.dart';
import 'messaging_repository.dart';

// Viewports register lightweight predicates rather than rebuilding providers
// during scroll. Covered routes and threads scrolled into history don't suppress.
class ChatVisibility {
  final _views = <Object, bool Function(String)>{};
  void register(Object owner, bool Function(String) visible) =>
      _views[owner] = visible;
  void remove(Object owner) => _views.remove(owner);
  bool shows(String peerId) => _views.values.any((visible) => visible(peerId));
}

final chatVisibilityProvider = Provider((ref) => ChatVisibility());

class MessageAlert {
  const MessageAlert({
    required this.userId,
    required this.peerId,
    required this.nickname,
    required this.message,
  });
  final String userId, peerId, nickname;
  final ChatMessage message;
}

final messageAlertsProvider = NotifierProvider<MessageAlerts, MessageAlert?>(
  MessageAlerts.new,
);

class MessageAlerts extends Notifier<MessageAlert?> {
  String? _userId;
  int _generation = 0;
  final _seen = <String>{};
  @override
  MessageAlert? build() {
    final userId = ref.watch(authStateProvider).asData?.value?.id;
    if (_userId != userId) {
      _generation++;
      _seen.clear();
      _userId = userId;
    }
    return null;
  }

  Future<void> incoming(ChatMessage message) async {
    if (WidgetsBinding.instance.lifecycleState != null &&
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    final generation = _generation;
    final userId = ref.read(authStateProvider).asData?.value?.id;
    final profile = ref.read(myProfileProvider).value;
    if (userId == null ||
        profile?.userId != userId ||
        profile?.isApproved != true ||
        message.recipientId != profile!.id ||
        message.senderId == profile.id ||
        message.isRead ||
        !_seen.add(message.id)) {
      return;
    }
    if (_seen.length > 256) _seen.remove(_seen.first);
    try {
      // The authorized RPC omits ignored senders. Never notify directly from
      // a raw realtime row or a stale cached nickname.
      final rows = await ref.read(messagingRepositoryProvider).conversations();
      if (!ref.mounted ||
          generation != _generation ||
          ref.read(authStateProvider).asData?.value?.id != userId ||
          ref.read(myProfileProvider).value?.id != profile.id ||
          ref.read(myProfileProvider).value?.isApproved != true) {
        return;
      }
      final row = rows
          .where(
            (row) =>
                row.id == message.conversationId &&
                row.peerId == message.senderId,
          )
          .firstOrNull;
      if (row == null || row.unread <= 0) return;
      if (state?.message.createdAt.isAfter(message.createdAt) == true) return;
      state = MessageAlert(
        userId: userId,
        peerId: row.peerId,
        nickname: row.nickname,
        message: message,
      );
    } catch (_) {
      // Failure to verify a sender must never expose an ignored conversation.
    }
  }
}

class MessageNotificationHost extends ConsumerStatefulWidget {
  const MessageNotificationHost({super.key, required this.child});
  final Widget child;
  @override
  ConsumerState<MessageNotificationHost> createState() =>
      _MessageNotificationHostState();
}

class _MessageNotificationHostState
    extends ConsumerState<MessageNotificationHost>
    with WidgetsBindingObserver {
  MessageAlert? _alert;
  Timer? _timer;
  bool get _foreground =>
      WidgetsBinding.instance.lifecycleState == null ||
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _dismiss();
  }

  void _dismiss() {
    _timer?.cancel();
    if (mounted && _alert != null) setState(() => _alert = null);
  }

  bool _eligible(MessageAlert alert) =>
      _foreground &&
      ref.read(authStateProvider).asData?.value?.id == alert.userId &&
      ref.read(myProfileProvider).value?.isApproved == true &&
      ref.read(myProfileProvider).value?.userId == alert.userId &&
      !ref.read(chatVisibilityProvider).shows(alert.peerId);
  void _receive(MessageAlert alert) {
    // Let the thread display/scroll the incoming row before deciding to alert.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_eligible(alert)) return;
      _timer?.cancel();
      setState(() => _alert = alert);
      _timer = Timer(const Duration(seconds: 5), _dismiss);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  Widget build(BuildContext context) {
    // Keep the inbox alive on edit/settings screens, once the owner is known.
    // Avoid starting messaging or its retry cycle during a profile-load failure.
    final owner = ref.watch(myProfileProvider).asData?.value;
    final userId = ref.watch(authStateProvider).asData?.value?.id;
    if (owner?.isApproved == true && owner?.userId == userId) {
      ref.watch(conversationsProvider);
    }
    ref.listen(messageAlertsProvider, (_, next) {
      if (next != null) _receive(next);
    });
    ref.listen(authStateProvider, (previous, next) {
      if (previous?.asData?.value?.id != next.asData?.value?.id) _dismiss();
    });
    ref.listen(myProfileProvider, (_, next) {
      if (next.value?.isApproved != true) _dismiss();
    });
    final alert = _alert;
    return Stack(
      children: [
        widget.child,
        if (alert != null)
          PositionedDirectional(
            top: 0,
            start: 12,
            end: 12,
            child: SafeArea(
              bottom: false,
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Material(
                      key: const ValueKey('new-message-banner'),
                      elevation: 8,
                      shadowColor: Colors.black26,
                      color: Theme.of(context).colorScheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(20),
                      clipBehavior: Clip.antiAlias,
                      child: Semantics(
                        liveRegion: true,
                        child: Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                onTap: () {
                                  final eligible = _eligible(alert);
                                  _dismiss();
                                  if (eligible) {
                                    ref
                                        .read(routerProvider)
                                        .push('/messages/${alert.peerId}');
                                  }
                                },
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.mark_chat_unread_outlined,
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.primary,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              context.l10n.newMessageFrom(
                                                alert.nickname,
                                              ),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: Theme.of(
                                                context,
                                              ).textTheme.labelLarge,
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              alert.message.content.replaceAll(
                                                RegExp(r'\s+'),
                                                ' ',
                                              ),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: Theme.of(
                                                context,
                                              ).textTheme.bodySmall,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Semantics(
                              label: context.l10n.close,
                              child: IconButton(
                                key: const ValueKey('dismiss-message-banner'),
                                onPressed: _dismiss,
                                icon: const Icon(Icons.close, size: 20),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
