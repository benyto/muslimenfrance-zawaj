import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers.dart';
import '../../core/widgets/common.dart';
import '../discovery/discovery_controller.dart';
import '../discovery/discovery_screen.dart';

class ProfileDetailScreen extends ConsumerWidget {
  const ProfileDetailScreen({super.key, required this.profileId});
  final String profileId;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: Text(context.l10n.profileDetails)),
    body: ref
        .watch(profileDetailProvider(profileId))
        .when(
          loading: () => Center(
            child: CircularProgressIndicator(
              semanticsLabel: context.l10n.loading,
            ),
          ),
          error: (error, _) => FailureView(
            error: error,
            onRetry: () => ref.invalidate(profileDetailProvider(profileId)),
          ),
          data: (profile) {
            final batch = PhotoBatch(profile.photoKeys, variant: 'display');
            final urls =
                ref.watch(photoUrlsProvider(batch)).asData?.value ?? {};
            final catalog = ref.watch(catalogProvider);
            final locale = Localizations.localeOf(context).languageCode;
            return SingleChildScrollView(
              child: PageBody(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (profile.photoKeys.isNotEmpty)
                      SizedBox(
                        height: 400,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: PageView(
                            children: profile.photoKeys
                                .map(
                                  (key) => MemberPhoto(
                                    url: urls['$key/display.webp'],
                                    label: profile.nickname,
                                  ),
                                )
                                .toList(),
                          ),
                        ),
                      ),
                    const SizedBox(height: 24),
                    Text(
                      profile.nickname,
                      style: Theme.of(context).textTheme.headlineLarge,
                    ),
                    Text(
                      [
                        context.l10n.yearsOld(profile.age),
                        if (profile.city != null) profile.city!,
                      ].join(' · '),
                    ),
                    if (profile.privatePhotoCount > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: Row(
                          children: [
                            const Icon(Icons.lock_outline),
                            const SizedBox(width: 8),
                            Expanded(child: Text(context.l10n.privatePhotos)),
                          ],
                        ),
                      ),
                    if (profile.bio?.isNotEmpty == true) ...[
                      const SizedBox(height: 28),
                      Text(
                        context.l10n.aboutYou,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(profile.bio!),
                    ],
                    if (profile.lookingFor?.isNotEmpty == true) ...[
                      const SizedBox(height: 28),
                      Text(
                        context.l10n.lookingFor,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(profile.lookingFor!),
                    ],
                    if (profile.origins.isNotEmpty) ...[
                      const SizedBox(height: 28),
                      Text(
                        context.l10n.origins,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Wrap(
                        spacing: 8,
                        children: profile.origins
                            .map(
                              (code) => Chip(
                                label: Text(catalog.countryLabel(code, locale)),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                    if (profile.languages.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      Text(
                        context.l10n.spokenLanguages,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Wrap(
                        spacing: 8,
                        children: profile.languages
                            .map(
                              (code) => Chip(
                                label: Text(
                                  catalog.languageLabel(code, locale),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
  );
}
