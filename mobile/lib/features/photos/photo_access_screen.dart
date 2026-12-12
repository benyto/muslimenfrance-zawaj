import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/widgets/common.dart';
import '../discovery/discovery_controller.dart';
import '../discovery/discovery_screen.dart';
import 'photo_access_repository.dart';
import 'photo_access_controller.dart';

class PhotoAccessScreen extends ConsumerWidget {
  const PhotoAccessScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = ref.watch(myPhotoAccessProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.photoAccessTitle),
        actions: [
          IconButton(
            tooltip: context.l10n.refresh,
            onPressed: () => ref.invalidate(myPhotoAccessProvider),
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
            onRetry: () => ref.invalidate(myPhotoAccessProvider),
          ),
        ),
        data: (rows) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(myPhotoAccessProvider);
            await ref.read(myPhotoAccessProvider.future);
          },
          child: ListView(
            padding: const EdgeInsets.all(16),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              Text(context.l10n.photoAccessIntro),
              const SizedBox(height: 16),
              if (rows.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 40),
                  child: Column(
                    children: [
                      const Icon(Icons.lock_person_outlined, size: 40),
                      const SizedBox(height: 12),
                      Text(
                        context.l10n.photoAccessEmpty,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              for (final status in ['pending', 'granted']) ...[
                if (rows.any((row) => row.status == status))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      status == 'pending'
                          ? context.l10n.photoAccessRequests
                          : context.l10n.photoAccessGranted,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                for (final row in rows.where((row) => row.status == status))
                  _AccessRow(
                    key: ValueKey('${row.viewerId}:${row.status}'),
                    entry: row,
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _AccessRow extends ConsumerWidget {
  const _AccessRow({super.key, required this.entry});
  final PhotoAccessEntry entry;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final action = ref.watch(photoAccessActionProvider(entry.viewerId));
    final urls =
        ref
            .watch(
              photoUrlsProvider(
                PhotoBatch([if (entry.photoKey != null) entry.photoKey!]),
              ),
            )
            .asData
            ?.value ??
        {};
    Future<void> decide(bool grant) async {
      if (!grant && entry.status == 'granted') {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(context.l10n.photoAccessRevoke),
            content: Text(context.l10n.photoAccessRevokeBody(entry.nickname)),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(context.l10n.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(context.l10n.photoAccessRevoke),
              ),
            ],
          ),
        );
        if (confirmed != true || !context.mounted) return;
      }
      await ref
          .read(photoAccessActionProvider(entry.viewerId).notifier)
          .decide(grant);
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              children: [
                SizedBox(
                  width: 44,
                  height: 44,
                  child: ClipOval(
                    child: MemberPhoto(
                      url: urls['${entry.photoKey}/thumb.webp'],
                      label: entry.nickname,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    entry.nickname,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                if (action.busy)
                  SizedBox(
                    width: 36,
                    height: 36,
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        semanticsLabel: context.l10n.loading,
                      ),
                    ),
                  )
                else ...[
                  if (entry.status == 'pending')
                    IconButton.filled(
                      key: ValueKey('grant-access-${entry.viewerId}'),
                      tooltip: context.l10n.photoAccessAllow,
                      onPressed: () => decide(true),
                      icon: const Icon(Icons.check),
                    ),
                  IconButton(
                    key: ValueKey('remove-access-${entry.viewerId}'),
                    tooltip: entry.status == 'granted'
                        ? context.l10n.photoAccessRevoke
                        : context.l10n.photoAccessDeny,
                    onPressed: () => decide(false),
                    icon: Icon(
                      entry.status == 'granted'
                          ? Icons.lock_outline
                          : Icons.close,
                    ),
                  ),
                ],
              ],
            ),
            if (action.error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: InlineError(
                  message: action.error!.message(context.l10n),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
