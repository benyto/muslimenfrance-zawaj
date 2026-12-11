import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/providers.dart';
import '../../app/preferences/app_preferences.dart';
import '../../app/preferences/preferences_controller.dart';
import '../../app/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/origin_flags.dart';
import '../profiles/profile_models.dart';
import '../messaging/profile_discussion.dart';
import 'discovery_controller.dart';
import 'discovery_filters_sheet.dart';

class MemberPhoto extends StatelessWidget {
  const MemberPhoto({super.key, this.url, this.label});
  final String? url, label;
  @override
  Widget build(BuildContext context) {
    final placeholder = ColoredBox(
      color: context.appColors.soft,
      child: Center(
        child: Icon(
          Icons.person_outline,
          size: 44,
          color: context.appColors.muted,
        ),
      ),
    );
    if (url == null) {
      return Semantics(label: context.l10n.noPhoto, child: placeholder);
    }
    return Image.network(
      url!,
      fit: BoxFit.cover,
      width: double.infinity,
      semanticLabel: label,
      errorBuilder: (_, _, _) => placeholder,
    );
  }
}

class DiscoveryScreen extends ConsumerWidget {
  const DiscoveryScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = ref.watch(discoveryProvider);
    final filter = ref.watch(discoveryFilterProvider);
    final layout = ref.watch(
      preferencesProvider.select((value) => value.profileListLayout),
    );
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: const BrandMark(),
        actions: [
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
          final batch = PhotoBatch(
            page.items.map((profile) => profile.photoKey).whereType<String>(),
          );
          final urls = ref.watch(photoUrlsProvider(batch)).asData?.value ?? {};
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
                            const _ProfileLayoutSwitch(),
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
                else if (layout == ProfileListLayout.rows)
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    sliver: SliverList.builder(
                      itemCount: page.items.length,
                      itemBuilder: (context, index) {
                        final profile = page.items[index];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _ProfileRow(
                            profile: profile,
                            url: urls['${profile.photoKey}/thumb.webp'],
                          ),
                        );
                      },
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    sliver: SliverLayoutBuilder(
                      builder: (context, constraints) {
                        final largeText =
                            MediaQuery.textScalerOf(context).scale(16) >= 24;
                        final columns =
                            largeText && constraints.crossAxisExtent < 600
                            ? 1
                            : constraints.crossAxisExtent >= 900
                            ? 4
                            : constraints.crossAxisExtent >= 600
                            ? 3
                            : 2;
                        final width =
                            (constraints.crossAxisExtent - (columns - 1) * 12) /
                            columns;
                        final scale =
                            MediaQuery.textScalerOf(context).scale(16) / 16;
                        return SliverGrid(
                          delegate: SliverChildBuilderDelegate((
                            context,
                            index,
                          ) {
                            final profile = page.items[index];
                            return _ProfileCard(
                              profile: profile,
                              url: urls['${profile.photoKey}/thumb.webp'],
                            );
                          }, childCount: page.items.length),
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: columns,
                                crossAxisSpacing: 12,
                                mainAxisSpacing: 16,
                                mainAxisExtent: width * 1.15 + 110 * scale + 56,
                              ),
                        );
                      },
                    ),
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

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.profile, this.url});
  final DiscoveryProfile profile;
  final String? url;
  @override
  Widget build(BuildContext context) => Card(
    key: ValueKey('profile-card-${profile.id}'),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => context.push('/profile/${profile.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: PhotoWithOrigins(
              origins: profile.origins,
              child: MemberPhoto(url: url, label: profile.nickname),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.nickname,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  context.l10n.yearsOld(profile.age),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (profile.city?.isNotEmpty == true)
                  Text(
                    profile.city!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: context.appColors.muted),
                  ),
                ProfileDiscussion(profileId: profile.id, listOnly: true),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _ProfileLayoutSwitch extends ConsumerWidget {
  const _ProfileLayoutSwitch();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(
      preferencesProvider.select((value) => value.profileListLayout),
    );
    final l10n = context.l10n;
    return Semantics(
      label: l10n.profileLayout,
      child: SegmentedButton<ProfileListLayout>(
        key: const ValueKey('profile-layout-switch'),
        showSelectedIcon: false,
        segments: [
          ButtonSegment(
            value: ProfileListLayout.cards,
            icon: const Icon(Icons.grid_view_rounded),
            tooltip: l10n.cardsView,
          ),
          ButtonSegment(
            value: ProfileListLayout.rows,
            icon: const Icon(Icons.view_list_rounded),
            tooltip: l10n.rowsView,
          ),
        ],
        selected: {selected},
        onSelectionChanged: (values) async {
          if (values.single == selected) return;
          try {
            await ref
                .read(preferencesProvider.notifier)
                .setProfileListLayout(values.single);
          } catch (_) {
            if (context.mounted) {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text(l10n.errorPreferenceSave)));
            }
          }
        },
      ),
    );
  }
}

class _ProfileRow extends StatelessWidget {
  const _ProfileRow({required this.profile, this.url});
  final DiscoveryProfile profile;
  final String? url;
  @override
  Widget build(BuildContext context) => Card(
    key: ValueKey('profile-row-${profile.id}'),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => context.push('/profile/${profile.id}'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 76,
                    height: 96,
                    child: PhotoWithOrigins(
                      origins: profile.origins,
                      compact: true,
                      child: MemberPhoto(url: url, label: profile.nickname),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        profile.nickname,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 5),
                      Text(context.l10n.yearsOld(profile.age)),
                      if (profile.city?.isNotEmpty == true) ...[
                        const SizedBox(height: 5),
                        Text(
                          profile.city!,
                          style: TextStyle(color: context.appColors.muted),
                        ),
                      ],
                      const SizedBox(height: 4),
                      ProfileDiscussion(profileId: profile.id, listOnly: true),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
