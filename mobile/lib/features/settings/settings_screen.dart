import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/preferences/preferences_controller.dart';
import '../../app/providers.dart';
import '../../core/network/app_failure.dart';
import '../../core/widgets/common.dart';
import 'legal_links.dart';
import 'account_settings_panel.dart';
import 'package:go_router/go_router.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preferences = ref.watch(preferencesProvider);
    final identity = ref.watch(authStateProvider).asData?.value;
    final l10n = context.l10n;
    Future<void> persist(Future<void> operation) async {
      try {
        await operation;
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.l10n.errorPreferenceSave)),
          );
        }
      }
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: SafeArea(
        child: SingleChildScrollView(
          child: PageBody(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.preferences,
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                Text(l10n.preferencesIntro),
                const SizedBox(height: 28),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.interfaceLanguage,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 12),
                        DropdownButton<String>(
                          key: const ValueKey('language-selector'),
                          value: preferences.languageCode ?? 'system',
                          isExpanded: true,
                          items: [
                            DropdownMenuItem(
                              value: 'system',
                              child: Text(l10n.systemSetting),
                            ),
                            const DropdownMenuItem(
                              value: 'fr',
                              child: Text('Français'),
                            ),
                            const DropdownMenuItem(
                              value: 'en',
                              child: Text('English'),
                            ),
                            const DropdownMenuItem(
                              value: 'ar',
                              child: Text('العربية'),
                            ),
                          ],
                          onChanged: (value) => persist(
                            ref
                                .read(preferencesProvider.notifier)
                                .setLanguage(value == 'system' ? null : value),
                          ),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          l10n.appearance,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        RadioGroup<ThemeMode>(
                          groupValue: preferences.themeMode,
                          onChanged: (value) {
                            if (value != null) {
                              persist(
                                ref
                                    .read(preferencesProvider.notifier)
                                    .setTheme(value),
                              );
                            }
                          },
                          child: Column(
                            children: [
                              RadioListTile(
                                value: ThemeMode.system,
                                title: Text(l10n.systemSetting),
                                secondary: const Icon(
                                  Icons.brightness_auto_outlined,
                                ),
                                contentPadding: EdgeInsets.zero,
                              ),
                              RadioListTile(
                                value: ThemeMode.light,
                                title: Text(l10n.lightMode),
                                secondary: const Icon(
                                  Icons.light_mode_outlined,
                                ),
                                contentPadding: EdgeInsets.zero,
                              ),
                              RadioListTile(
                                value: ThemeMode.dark,
                                title: Text(l10n.darkMode),
                                secondary: const Icon(Icons.dark_mode_outlined),
                                contentPadding: EdgeInsets.zero,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                if (ref.watch(myProfileProvider).value?.isApproved == true) ...[
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.favorite_border),
                      title: Text(l10n.favorites),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push('/favorites'),
                    ),
                  ),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.person_off_outlined),
                      title: Text(l10n.ignoredProfiles),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push('/ignored'),
                    ),
                  ),
                ],
                if (identity != null &&
                    ref.watch(myProfileProvider).value != null)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.lock_person_outlined),
                      title: Text(l10n.photoAccessTitle),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push('/photo-access'),
                    ),
                  ),
                if (identity != null)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            l10n.account,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          if (identity.email != null)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Text(
                                identity.email!,
                                textDirection: TextDirection.ltr,
                              ),
                            ),
                          OutlinedButton.icon(
                            icon: const Icon(Icons.logout),
                            label: Text(l10n.signOut),
                            onPressed: () async {
                              final confirmed = await showDialog<bool>(
                                context: context,
                                builder: (context) => AlertDialog(
                                  title: Text(context.l10n.signOutTitle),
                                  content: Text(context.l10n.signOutBody),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(context, false),
                                      child: Text(context.l10n.cancel),
                                    ),
                                    FilledButton(
                                      onPressed: () =>
                                          Navigator.pop(context, true),
                                      child: Text(context.l10n.signOut),
                                    ),
                                  ],
                                ),
                              );
                              if (confirmed != true) return;
                              try {
                                await ref
                                    .read(authRepositoryProvider)
                                    .signOut();
                              } catch (error) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        AppFailure.from(
                                          error,
                                        ).message(context.l10n),
                                      ),
                                    ),
                                  );
                                }
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                if (identity != null) const AccountSettingsPanel(),
                const SizedBox(height: 16),
                const LegalLinks(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
