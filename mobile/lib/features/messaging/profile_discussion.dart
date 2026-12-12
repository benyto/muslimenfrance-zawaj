import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/widgets/common.dart';
import 'messaging_controller.dart';

class ProfileDiscussion extends ConsumerWidget {
  const ProfileDiscussion({
    super.key,
    required this.profileId,
    this.filled = false,
    this.listOnly = false,
    this.actionKey,
  });
  final String profileId;
  final bool filled, listOnly;
  final Key? actionKey;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = ref.watch(conversationsProvider).asData?.value;
    final conversation = rows
        ?.where((row) => row.peerId == profileId)
        .firstOrNull;
    final known = rows != null;
    final total = conversation == null ? 0 : conversation.messageCount;
    final unread = conversation?.unread ?? 0;
    final existing = conversation != null && total != 0;
    if (listOnly && (!known || !existing)) return const SizedBox.shrink();
    final l10n = context.l10n;
    final label = !known
        ? l10n.discussion
        : existing
        ? l10n.resumeDiscussion
        : l10n.startDiscussion;
    final description = [
      label,
      if (!listOnly && known && total != null)
        l10n.discussionMessageCount(total),
      if (known && (!listOnly || unread > 0)) l10n.discussionNewCount(unread),
    ].join(' · ');
    final scheme = Theme.of(context).colorScheme;
    void open() => context.push('/messages/$profileId');
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.chat_bubble_outline, size: 19),
        if (!listOnly && known && total != null) ...[
          const SizedBox(width: 6),
          Flexible(
            child: Tooltip(
              message: l10n.discussionMessageCount(total),
              child: Text(
                NumberFormat.compact(
                  locale: Localizations.localeOf(context).toLanguageTag(),
                ).format(total),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
        if (known && unread > 0) ...[
          const SizedBox(width: 6),
          Tooltip(
            message: l10n.discussionNewCount(unread),
            child: Container(
              key: ValueKey('discussion-unread-$profileId'),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: ShapeDecoration(
                shape: const StadiumBorder(),
                color: scheme.secondaryContainer,
              ),
              child: Text(
                unread > 99 ? '99+' : '$unread',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: scheme.onSecondaryContainer,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
        if (!listOnly) ...[
          const SizedBox(width: 6),
          Icon(
            !known
                ? Icons.chevron_right
                : existing
                ? Icons.arrow_forward_rounded
                : Icons.add_rounded,
            size: 17,
          ),
        ],
      ],
    );
    final style = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(48, 44)),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      ),
      shape: const WidgetStatePropertyAll(StadiumBorder()),
      backgroundColor: !filled && unread > 0
          ? WidgetStatePropertyAll(
              scheme.primaryContainer.withValues(alpha: .35),
            )
          : null,
    );
    return Align(
      key: ValueKey('discussion-$profileId'),
      widthFactor: listOnly ? 1 : null,
      alignment: AlignmentDirectional.centerEnd,
      child: Semantics(
        button: true,
        label: description,
        excludeSemantics: true,
        child: Tooltip(
          message: label,
          excludeFromSemantics: true,
          child: filled
              ? FilledButton(
                  key: actionKey,
                  onPressed: open,
                  style: style,
                  child: content,
                )
              : listOnly
              ? TextButton(
                  key: actionKey,
                  onPressed: open,
                  style: style,
                  child: content,
                )
              : OutlinedButton(
                  key: actionKey,
                  onPressed: open,
                  style: style,
                  child: content,
                ),
        ),
      ),
    );
  }
}
