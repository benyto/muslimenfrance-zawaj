import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/widgets/common.dart';
import 'photo_access_controller.dart';

// Proactive sharing from a chat, independent of access to the peer's photos.
class PhotoAccessToggle extends ConsumerWidget {
  const PhotoAccessToggle({
    super.key,
    required this.peerId,
    required this.nickname,
  });
  final String peerId, nickname;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(myPhotoAccessProvider);
    final action = ref.watch(photoAccessActionProvider(peerId));
    final granted =
        entries.asData?.value.any(
          (row) => row.viewerId == peerId && row.status == 'granted',
        ) ==
        true;
    if (entries.hasError) {
      return IconButton(
        tooltip: context.l10n.retry,
        onPressed: () => ref.invalidate(myPhotoAccessProvider),
        icon: const Icon(Icons.lock_reset),
      );
    }
    return IconButton(
      key: const ValueKey('share-private-photos'),
      tooltip: granted
          ? context.l10n.photoAccessRevoke
          : context.l10n.photoAccessShare,
      onPressed: !entries.hasValue || action.busy
          ? null
          : () async {
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: Text(
                    granted
                        ? context.l10n.photoAccessRevoke
                        : context.l10n.photoAccessShare,
                  ),
                  content: Text(
                    granted
                        ? context.l10n.photoAccessRevokeBody(nickname)
                        : context.l10n.photoAccessShareBody(nickname),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: Text(context.l10n.cancel),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: Text(
                        granted
                            ? context.l10n.photoAccessRevoke
                            : context.l10n.photoAccessAllow,
                      ),
                    ),
                  ],
                ),
              );
              if (confirmed != true || !context.mounted) return;
              final success = await ref
                  .read(photoAccessActionProvider(peerId).notifier)
                  .decide(!granted);
              if (!success && context.mounted) {
                final error = ref.read(photoAccessActionProvider(peerId)).error;
                if (error != null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(error.message(context.l10n))),
                  );
                }
              }
            },
      icon: action.busy
          ? SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                semanticsLabel: context.l10n.loading,
              ),
            )
          : Icon(
              granted
                  ? Icons.no_photography_outlined
                  : Icons.add_photo_alternate_outlined,
            ),
    );
  }
}
