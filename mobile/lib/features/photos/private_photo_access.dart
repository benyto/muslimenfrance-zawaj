import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/widgets/common.dart';
import '../profiles/profile_models.dart';
import 'photo_access_controller.dart';

class PrivatePhotoAccess extends ConsumerWidget {
  const PrivatePhotoAccess({
    super.key,
    required this.profile,
    this.gallery = false,
  });
  final ProfileDetail profile;
  final bool gallery;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final action = ref.watch(photoAccessActionProvider(profile.id));
    final pending =
        profile.photoAccessStatus == PhotoAccessStatus.pending ||
        action.completed;
    if (gallery) {
      return ColoredBox(
        key: const ValueKey('private-photo-placeholder'),
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: Center(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.lock_outline,
                    size: 48,
                    color: Theme.of(context).colorScheme.outline,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    context.l10n.privatePhotoCount(1),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    pending
                        ? context.l10n.photoAccessSent
                        : context.l10n.photoAccessPrivateHint,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  if (action.busy)
                    CircularProgressIndicator(
                      semanticsLabel: context.l10n.loading,
                    )
                  else if (pending)
                    Tooltip(
                      message: context.l10n.photoAccessSent,
                      child: const Icon(Icons.schedule),
                    )
                  else if (profile.photoAccessStatus == PhotoAccessStatus.none)
                    IconButton.filledTonal(
                      key: const ValueKey('request-photo-access'),
                      tooltip: context.l10n.photoAccessRequest,
                      onPressed: () => ref
                          .read(photoAccessActionProvider(profile.id).notifier)
                          .request(),
                      icon: const Icon(Icons.lock_open_outlined),
                    ),
                  if (action.error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: InlineError(
                        message: action.error!.message(context.l10n),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.lock_outline),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.l10n.privatePhotoCount(
                          profile.privatePhotoCount,
                        ),
                      ),
                      Text(
                        pending
                            ? context.l10n.photoAccessSent
                            : context.l10n.photoAccessPrivateHint,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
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
                else if (pending)
                  Tooltip(
                    message: context.l10n.photoAccessSent,
                    child: const Icon(Icons.schedule),
                  )
                else if (profile.photoAccessStatus == PhotoAccessStatus.none)
                  IconButton.filledTonal(
                    key: const ValueKey('request-photo-access'),
                    tooltip: context.l10n.photoAccessRequest,
                    onPressed: () => ref
                        .read(photoAccessActionProvider(profile.id).notifier)
                        .request(),
                    icon: const Icon(Icons.lock_open_outlined),
                  ),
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
