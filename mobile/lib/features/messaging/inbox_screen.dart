import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/widgets/common.dart';
import '../discovery/discovery_controller.dart';
import '../discovery/discovery_screen.dart';
import 'message_models.dart';
import 'messaging_controller.dart';

class InboxScreen extends ConsumerWidget {
  const InboxScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = ref.watch(conversationsProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.messages),
        actions: [
          IconButton(
            tooltip: context.l10n.refresh,
            onPressed: () => ref.read(conversationsProvider.notifier).refresh(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: result.when(
        loading: () => Center(
          child: CircularProgressIndicator(
            semanticsLabel: context.l10n.loading,
          ),
        ),
        error: (error, _) => SingleChildScrollView(
          child: FailureView(
            error: error,
            onRetry: () => ref.invalidate(conversationsProvider),
          ),
        ),
        data: (rows) => _Conversations(rows: rows),
      ),
    );
  }
}

class _Conversations extends ConsumerWidget {
  const _Conversations({required this.rows});
  final List<ConversationSummary> rows;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final urls =
        ref
            .watch(
              photoUrlsProvider(
                PhotoBatch(rows.map((row) => row.photoKey).whereType<String>()),
              ),
            )
            .asData
            ?.value ??
        {};
    final locale = Localizations.localeOf(context).toLanguageTag();
    return RefreshIndicator(
      onRefresh: () => ref.read(conversationsProvider.notifier).refresh(),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: rows.isEmpty ? 1 : rows.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, index) {
          if (rows.isEmpty) {
            return PageBody(
              child: Column(
                children: [
                  const Icon(Icons.forum_outlined, size: 48),
                  const SizedBox(height: 16),
                  Text(
                    context.l10n.noConversations,
                    style: Theme.of(context).textTheme.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    context.l10n.noConversationsBody,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton(
                    onPressed: () => context.go('/discover'),
                    child: Text(context.l10n.discover),
                  ),
                ],
              ),
            );
          }
          final row = rows[index];
          return ListTile(
            key: ValueKey('conversation-${row.id}'),
            contentPadding: const EdgeInsets.symmetric(
              vertical: 12,
              horizontal: 4,
            ),
            leading: SizedBox(
              width: 48,
              height: 48,
              child: ClipOval(
                child: MemberPhoto(
                  url: urls['${row.photoKey}/thumb.webp'],
                  label: row.nickname,
                ),
              ),
            ),
            title: Text(
              row.nickname,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: row.unread > 0
                    ? FontWeight.bold
                    : FontWeight.normal,
              ),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row.lastContent ?? '',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (row.lastAt != null)
                  Text(
                    DateFormat.MMMd(
                      locale,
                    ).add_Hm().format(row.lastAt!.toLocal()),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ],
            ),
            trailing: row.unread == 0
                ? null
                : Semantics(
                    label: context.l10n.unreadMessages(row.unread),
                    child: ExcludeSemantics(
                      child: Badge(
                        label: Text(row.unread > 99 ? '99+' : '${row.unread}'),
                      ),
                    ),
                  ),
            onTap: () => context.push('/messages/${row.peerId}'),
          );
        },
      ),
    );
  }
}
