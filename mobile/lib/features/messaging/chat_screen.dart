import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../app/providers.dart';
import '../../core/network/app_failure.dart';
import '../../core/widgets/common.dart';
import 'message_models.dart';
import 'message_notifications.dart';
import '../photos/photo_access_toggle.dart';
import '../relationships/relationship_controls.dart';
import 'messaging_controller.dart';

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.peerId});
  final String peerId;
  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen>
    with WidgetsBindingObserver {
  final _draft = TextEditingController();
  final _scroll = ScrollController();
  final _viewport = GlobalKey();
  final _messageKeys = <String, GlobalKey>{};
  bool _readScheduled = false;
  ModalRoute<dynamic>? _route;
  late final ChatVisibility _visibility;
  bool get _pinned => !_scroll.hasClients || _scroll.offset < 80;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scroll.addListener(_scheduleRead);
    _visibility = ref.read(chatVisibilityProvider);
    _visibility.register(
      this,
      (peerId) =>
          mounted &&
          _route?.isCurrent == true &&
          peerId == widget.peerId &&
          _pinned,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
  }

  @override
  void dispose() {
    _visibility.remove(this);
    WidgetsBinding.instance.removeObserver(this);
    _draft.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      unawaited(ref.read(threadProvider(widget.peerId).notifier).refresh());
      _scheduleRead();
    }
  }

  void _scheduleRead() {
    if (_readScheduled || !mounted) return;
    _readScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _readScheduled = false;
      if (!mounted ||
          ModalRoute.of(context)?.isCurrent != true ||
          (WidgetsBinding.instance.lifecycleState != null &&
              WidgetsBinding.instance.lifecycleState !=
                  AppLifecycleState.resumed)) {
        return;
      }
      final viewport = _viewport.currentContext?.findRenderObject();
      if (viewport is! RenderBox || !viewport.hasSize) return;
      final bounds = viewport.localToGlobal(Offset.zero) & viewport.size;
      final visible = <String>[];
      for (final entry in _messageKeys.entries) {
        final box = entry.value.currentContext?.findRenderObject();
        if (box is! RenderBox || !box.attached || !box.hasSize) continue;
        final rect = box.localToGlobal(Offset.zero) & box.size;
        if (bounds.overlaps(rect) &&
            bounds.intersect(rect).height >=
                (rect.height < 48 ? rect.height : 48)) {
          visible.add(entry.key);
        }
      }
      unawaited(
        ref
            .read(threadProvider(widget.peerId).notifier)
            .markVisibleRead(visible),
      );
    });
  }

  void _toLatest() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _scheduleRead();
  }

  Future<void> _send() async {
    final text = _draft.text;
    final sent = await ref
        .read(threadProvider(widget.peerId).notifier)
        .send(text);
    if (!mounted || !sent) return;
    if (_draft.text == text) setState(_draft.clear);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _toLatest();
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(authStateProvider, (previous, next) {
      if (previous?.asData?.value?.id != next.asData?.value?.id) {
        _draft.clear();
        _messageKeys.clear();
      }
    });
    final state = ref.watch(threadProvider(widget.peerId));
    final myId = ref.watch(myProfileProvider).asData?.value?.id;
    final profile = ref.watch(profileDetailProvider(widget.peerId));
    final inbox = ref.watch(conversationsProvider).asData?.value ?? [];
    final cachedName = inbox
        .where((row) => row.peerId == widget.peerId)
        .firstOrNull
        ?.nickname;
    final name =
        profile.asData?.value.nickname ??
        cachedName ??
        context.l10n.profileDetails;
    ref.listen(threadProvider(widget.peerId), (previous, next) {
      if (next.messages != previous?.messages) {
        if (_pinned &&
            next.messages.firstOrNull?.id !=
                previous?.messages.firstOrNull?.id) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _toLatest();
          });
        }
        _scheduleRead();
      }
    });
    final ids = state.messages.map((m) => m.id).toSet();
    _messageKeys.removeWhere((id, _) => !ids.contains(id));
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/messages');
            }
          },
        ),
        title: Tooltip(
          message: l10n.profileDetails,
          child: TextButton(
            key: const ValueKey('chat-peer-profile'),
            onPressed: () => context.push('/profile/${widget.peerId}'),
            style: TextButton.styleFrom(
              alignment: AlignmentDirectional.centerStart,
              padding: const EdgeInsets.symmetric(vertical: 12),
              foregroundColor: Theme.of(context).colorScheme.onSurface,
            ),
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
        ),
        actions: [
          RelationshipControls(
            peerId: widget.peerId,
            showFavorite: false,
            onRefresh: () =>
                ref.read(threadProvider(widget.peerId).notifier).refresh(),
          ),
          PhotoAccessToggle(peerId: widget.peerId, nickname: name),
          IconButton(
            key: const ValueKey('chat-peer-profile-icon'),
            tooltip: l10n.profileDetails,
            onPressed: () => context.push('/profile/${widget.peerId}'),
            icon: const Icon(Icons.person_outline),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            if (state.error != null)
              Flexible(
                flex: 0,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(context).height * .25,
                  ),
                  child: SingleChildScrollView(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: InlineError(
                        message: state.error!.kind == FailureKind.network
                            ? '${state.error!.message(l10n)} ${l10n.messageDeliveryHint}'
                            : state.error!.message(l10n),
                      ),
                    ),
                  ),
                ),
              ),
            Expanded(
              child: SizedBox.expand(
                key: _viewport,
                child: state.loading
                    ? Center(
                        child: CircularProgressIndicator(
                          semanticsLabel: l10n.loading,
                        ),
                      )
                    : state.messages.isEmpty
                    ? Center(
                        child: SingleChildScrollView(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              l10n.noMessages,
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      )
                    : ListView.builder(
                        key: const ValueKey('chat-messages'),
                        controller: _scroll,
                        reverse: true,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        itemCount:
                            state.messages.length + (state.hasMore ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (index == state.messages.length) {
                            return Center(
                              child: state.loadingMore
                                  ? CircularProgressIndicator(
                                      semanticsLabel: l10n.loading,
                                    )
                                  : TextButton(
                                      onPressed: () => ref
                                          .read(
                                            threadProvider(
                                              widget.peerId,
                                            ).notifier,
                                          )
                                          .loadMore(),
                                      child: Text(l10n.olderMessages),
                                    ),
                            );
                          }
                          final message = state.messages[index];
                          final mine = message.senderId == myId;
                          return GestureDetector(
                            onLongPress: mine
                                ? null
                                : () => showReportDialog(
                                    context,
                                    type: 'message',
                                    id: message.id,
                                  ),
                            child: _MessageBubble(
                              key: _messageKeys.putIfAbsent(
                                message.id,
                                GlobalKey.new,
                              ),
                              message: message,
                              mine: mine,
                            ),
                          );
                        },
                      ),
              ),
            ),
            if (!_pinned &&
                state.messages.any((m) => m.recipientId == myId && !m.isRead))
              TextButton.icon(
                onPressed: _toLatest,
                icon: const Icon(Icons.arrow_downward),
                label: Text(l10n.newMessages),
              ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      key: const ValueKey('message-draft'),
                      controller: _draft,
                      enabled:
                          !state.sending &&
                          !state.loading &&
                          myId != widget.peerId,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 1000,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        labelText: l10n.messagePlaceholder,
                        counterText: '',
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: state.sending
                        ? SizedBox(
                            width: 48,
                            height: 48,
                            child: Center(
                              child: CircularProgressIndicator(
                                semanticsLabel: l10n.sendingMessage,
                              ),
                            ),
                          )
                        : IconButton.filled(
                            key: const ValueKey('send-message'),
                            tooltip: l10n.sendMessage,
                            onPressed:
                                state.loading ||
                                    _draft.text.trim().isEmpty ||
                                    myId == widget.peerId
                                ? null
                                : _send,
                            icon: const Icon(Icons.send),
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({super.key, required this.message, required this.mine});
  final ChatMessage message;
  final bool mine;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final locale = Localizations.localeOf(context).toLanguageTag();
    return Align(
      alignment: mine
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: Container(
        key: ValueKey('message-${message.id}'),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * .84,
        ),
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: mine
              ? scheme.primaryContainer
              : scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message.content,
              style: TextStyle(
                color: mine ? scheme.onPrimaryContainer : scheme.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  DateFormat.MMMd(
                    locale,
                  ).add_Hm().format(message.createdAt.toLocal()),
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                if (mine)
                  Semantics(
                    label: message.isRead
                        ? context.l10n.messageRead
                        : context.l10n.messageSent,
                    child: Tooltip(
                      message: message.isRead
                          ? context.l10n.messageRead
                          : context.l10n.messageSent,
                      child: Icon(
                        message.isRead ? Icons.done_all : Icons.check,
                        size: 16,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
