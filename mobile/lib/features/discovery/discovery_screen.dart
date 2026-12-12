export '../profiles/profile_list.dart' show MemberPhoto;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../profiles/profile_models.dart';
import '../profiles/profile_list.dart';
import 'discovery_controller.dart';
import 'discovery_filters_sheet.dart';

class DiscoveryScreen extends ConsumerWidget {
  const DiscoveryScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = ref.watch(discoveryProvider);
    final filter = ref.watch(discoveryFilterProvider);
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: const BrandMark(),
        actions: [
          IconButton(
            key: const ValueKey('home-favorites'),
            tooltip: l10n.favorites,
            icon: const Icon(Icons.favorite_border),
            onPressed: () => context.push('/favorites'),
          ),
          IconButton(
            tooltip: l10n.settings,
            icon: const Icon(Icons.tune),
            onPressed: () => context.go('/settings'),
          ),
        ],
      ),
      body: result.when(
        loading: () => Center(
          child: CircularProgressIndicator(semanticsLabel: l10n.loading),
        ),
        error: (error, _) => FailureView(
          error: error,
          onRetry: () => ref.invalidate(discoveryProvider),
        ),
        data: (page) {
          final catalog = ref.watch(catalogProvider);
          final locale = Localizations.localeOf(context).languageCode;
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(discoveryProvider);
              await ref.read(discoveryProvider.future);
            },
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.discover,
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          l10n.discoverIntro,
                          style: TextStyle(color: context.appColors.muted),
                        ),
                        const SizedBox(height: 24),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                icon: const Icon(Icons.tune),
                                label: Text(
                                  filter.count == 0
                                      ? l10n.filters
                                      : '${l10n.filters} (${filter.count})',
                                ),
                                onPressed: () async {
                                  final next =
                                      await showModalBottomSheet<
                                        DiscoveryFilter
                                      >(
                                        context: context,
                                        isScrollControlled: true,
                                        useSafeArea: true,
                                        builder: (_) => DiscoveryFiltersSheet(
                                          filter: filter,
                                        ),
                                      );
                                  if (next != null && context.mounted) {
                                    ref
                                        .read(discoveryFilterProvider.notifier)
                                        .update(next);
                                  }
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            const ProfileLayoutSwitch(),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(l10n.profileCount(page.items.length)),
                            if (filter.count > 0)
                              TextButton(
                                onPressed: () => ref
                                    .read(discoveryFilterProvider.notifier)
                                    .update(const DiscoveryFilter()),
                                child: Text(l10n.resetFilters),
                              ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        if (filter.origins.isNotEmpty ||
                            filter.languages.isNotEmpty)
                          Wrap(
                            spacing: 8,
                            children: [
                              for (final code in filter.origins)
                                Chip(
                                  label: Text(
                                    catalog.countryLabel(code, locale),
                                  ),
                                ),
                              for (final code in filter.languages)
                                Chip(
                                  label: Text(
                                    catalog.languageLabel(code, locale),
                                  ),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
                if (page.items.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: PageBody(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.travel_explore_outlined,
                            size: 48,
                            color: context.appColors.muted,
                          ),
                          const SizedBox(height: 20),
                          Text(
                            l10n.noProfiles,
                            style: Theme.of(context).textTheme.titleLarge,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            l10n.noProfilesBody,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ProfileResultsSliver(
                    items: page.items
                        .map(ProfileListItem.fromDiscovery)
                        .toList(),
                  ),
                SliverPadding(
                  padding: const EdgeInsets.all(24),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      children: [
                        if (page.moreError != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: InlineError(
                              message: page.moreError!.message(l10n),
                            ),
                          ),
                        if (page.hasMore)
                          BusyButton(
                            label: l10n.loadMore,
                            busy: page.loadingMore,
                            onPressed: () =>
                                ref.read(discoveryProvider.notifier).loadMore(),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
