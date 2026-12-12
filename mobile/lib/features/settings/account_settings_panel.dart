import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/providers.dart';
import '../../core/widgets/common.dart';
import 'account_controller.dart';

class AccountSettingsPanel extends ConsumerWidget {
  const AccountSettingsPanel({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final settings = ref.watch(memberSettingsProvider);
    final action = ref.watch(accountActionProvider);
    final userId = ref.watch(authStateProvider).asData?.value?.id;
    final prefs = settings.asData?.value;
    final enabled = !action.busy && !action.deleted;
    final cooldowns = {
      0: l.emailEveryMessage,
      15: l.email15Minutes,
      30: l.email30Minutes,
      60: l.email1Hour,
      180: l.email3Hours,
      1440: l.email24Hours,
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l.privacyNotifications,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (settings.isLoading) const LinearProgressIndicator(),
            if (settings.hasError)
              FailureView(
                error: settings.error!,
                onRetry: () => ref.invalidate(memberSettingsProvider),
              ),
            if (prefs != null) ...[
              SwitchListTile.adaptive(
                key: const ValueKey('online-visibility'),
                contentPadding: EdgeInsets.zero,
                title: Text(l.onlineVisibility),
                subtitle: Text(l.onlineVisibilityHint),
                value: prefs.online,
                onChanged: enabled
                    ? (v) => ref
                          .read(accountActionProvider.notifier)
                          .save(online: v)
                    : null,
              ),
              SwitchListTile.adaptive(
                key: const ValueKey('email-notifications'),
                contentPadding: EdgeInsets.zero,
                title: Text(l.emailMessages),
                value: prefs.email,
                onChanged: enabled
                    ? (v) => ref
                          .read(accountActionProvider.notifier)
                          .save(email: v, cooldown: prefs.cooldown)
                    : null,
              ),
              if (prefs.email)
                DropdownButtonFormField<int>(
                  key: ValueKey('email-cooldown-${prefs.cooldown}'),
                  initialValue: prefs.cooldown,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: l.emailCooldown),
                  items: [
                    for (final entry in cooldowns.entries)
                      DropdownMenuItem(
                        value: entry.key,
                        child: Text(entry.value),
                      ),
                    if (!cooldowns.containsKey(prefs.cooldown))
                      DropdownMenuItem(
                        value: prefs.cooldown,
                        child: Text(l.emailMinutes(prefs.cooldown)),
                      ),
                  ],
                  onChanged: enabled
                      ? (v) => ref
                            .read(accountActionProvider.notifier)
                            .save(email: true, cooldown: v)
                      : null,
                ),
            ],
            const SizedBox(height: 20),
            Text(
              l.personalData,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(l.exportDataHint),
            const SizedBox(height: 12),
            Builder(
              builder: (buttonContext) => OutlinedButton.icon(
                key: const ValueKey('export-account'),
                icon: const Icon(Icons.download_outlined),
                label: Text(l.exportData),
                onPressed: enabled
                    ? () {
                        final box =
                            buttonContext.findRenderObject() as RenderBox?;
                        if (box == null || !box.hasSize) return;
                        ref
                            .read(accountActionProvider.notifier)
                            .export(box.localToGlobal(Offset.zero) & box.size);
                      }
                    : null,
              ),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              key: const ValueKey('delete-account'),
              icon: const Icon(Icons.delete_outline),
              label: Text(action.deleted ? l.finishSignOut : l.deleteAccount),
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
              ),
              onPressed: action.busy
                  ? null
                  : () async {
                      if (!action.deleted) {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (context) => AlertDialog(
                            scrollable: true,
                            title: Text(l.deleteAccount),
                            content: Text(l.deleteAccountHint),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(context, false),
                                child: Text(l.cancel),
                              ),
                              FilledButton(
                                key: const ValueKey('confirm-delete-account'),
                                style: FilledButton.styleFrom(
                                  backgroundColor: Theme.of(
                                    context,
                                  ).colorScheme.error,
                                ),
                                onPressed: () => Navigator.pop(context, true),
                                child: Text(l.deletePermanently),
                              ),
                            ],
                          ),
                        );
                        if (confirmed != true ||
                            !context.mounted ||
                            ref.read(authStateProvider).asData?.value?.id !=
                                userId) {
                          return;
                        }
                      }
                      final success = await ref
                          .read(accountActionProvider.notifier)
                          .delete();
                      if (success &&
                          context.mounted &&
                          (ref.read(authStateProvider).asData?.value == null ||
                              ref.read(authStateProvider).asData?.value?.id ==
                                  userId)) {
                        context.go('/login');
                      }
                    },
            ),
            if (action.busy)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: LinearProgressIndicator(semanticsLabel: l.loading),
              ),
            if (action.error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: InlineError(message: action.error!.message(l)),
              ),
          ],
        ),
      ),
    );
  }
}
