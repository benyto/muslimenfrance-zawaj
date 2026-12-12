import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/preferences/app_preferences.dart';
import '../../app/preferences/preferences_controller.dart';
import '../../app/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/origin_flags.dart';
import '../discovery/discovery_controller.dart';
import '../messaging/profile_discussion.dart';
import 'profile_models.dart';

class ProfileListItem {
  const ProfileListItem({
    required this.id,
    required this.nickname,
    this.age,
    this.city,
    this.photoKey,
    this.origins = const [],
  });
  factory ProfileListItem.fromDiscovery(DiscoveryProfile p) => ProfileListItem(
    id: p.id,
    nickname: p.nickname,
    age: p.age,
    city: p.city,
    photoKey: p.photoKey,
    origins: p.origins,
  );
  final String id, nickname;
  final int? age;
  final String? city, photoKey;
  final List<String> origins;
}

class ProfileResultsSliver extends ConsumerWidget {
  const ProfileResultsSliver({super.key, required this.items, this.actions});
  final List<ProfileListItem> items;
  final Widget Function(ProfileListItem)? actions;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final layout = ref.watch(
      preferencesProvider.select((p) => p.profileListLayout),
    );
    final urls =
        ref
            .watch(
              photoUrlsProvider(
                PhotoBatch(items.map((p) => p.photoKey).whereType<String>()),
              ),
            )
            .asData
            ?.value ??
        {};
    return layout == ProfileListLayout.rows
        ? SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverList.builder(
              itemCount: items.length,
              itemBuilder: (context, index) {
                final profile = items[index];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: ProfileListRow(
                    profile: profile,
                    url: urls['${profile.photoKey}/thumb.webp'],
                    actions: actions?.call(profile),
                  ),
                );
              },
            ),
          )
        : SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverLayoutBuilder(
              builder: (context, constraints) {
                final largeText =
                    MediaQuery.textScalerOf(context).scale(16) >= 24;
                final columns = largeText && constraints.crossAxisExtent < 600
                    ? 1
                    : constraints.crossAxisExtent >= 900
                    ? 4
                    : constraints.crossAxisExtent >= 600
                    ? 3
                    : 2;
                final width =
                    (constraints.crossAxisExtent - (columns - 1) * 12) /
                    columns;
                final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
                final maxOrigins = items.fold<int>(
                  0,
                  (count, item) =>
                      item.origins.length > count ? item.origins.length : count,
                );
                final flagsPerLine = ((width - 44) / 38).floor().clamp(1, 10);
                final originHeight = maxOrigins > 2
                    ? (maxOrigins / flagsPerLine).ceil() * 38.0
                    : 0.0;
                return SliverGrid(
                  delegate: SliverChildBuilderDelegate((context, index) {
                    final profile = items[index];
                    return ProfileListCard(
                      profile: profile,
                      url: urls['${profile.photoKey}/thumb.webp'],
                      actions: actions?.call(profile),
                    );
                  }, childCount: items.length),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 16,
                    mainAxisExtent:
                        width * 1.15 +
                        110 * scale +
                        56 +
                        (actions == null ? 0 : 48) +
                        originHeight,
                  ),
                );
              },
            ),
          );
  }
}

class ProfileListCard extends StatelessWidget {
  const ProfileListCard({
    super.key,
    required this.profile,
    this.url,
    this.actions,
  });
  final ProfileListItem profile;
  final String? url;
  final Widget? actions;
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
            child: MemberPhoto(url: url, label: profile.nickname),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ProfileAlias(
                  nickname: profile.nickname,
                  origins: profile.origins,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                if (profile.age != null)
                  Text(
                    context.l10n.yearsOld(profile.age!),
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
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ProfileDiscussion(profileId: profile.id, listOnly: true),
                      ?actions,
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class ProfileLayoutSwitch extends ConsumerWidget {
  const ProfileLayoutSwitch({super.key});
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

class ProfileListRow extends StatelessWidget {
  const ProfileListRow({
    super.key,
    required this.profile,
    this.url,
    this.actions,
  });
  final ProfileListItem profile;
  final String? url;
  final Widget? actions;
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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 76,
                    height: 96,
                    child: MemberPhoto(url: url, label: profile.nickname),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ProfileAlias(
                        nickname: profile.nickname,
                        origins: profile.origins,
                        compact: true,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 5),
                      if (profile.age != null)
                        Text(context.l10n.yearsOld(profile.age!)),
                      if (profile.city?.isNotEmpty == true) ...[
                        const SizedBox(height: 5),
                        Text(
                          profile.city!,
                          style: TextStyle(color: context.appColors.muted),
                        ),
                      ],
                      const SizedBox(height: 4),
                      SizedBox(
                        width: double.infinity,
                        child: Wrap(
                          alignment: WrapAlignment.end,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            ProfileDiscussion(
                              profileId: profile.id,
                              listOnly: true,
                            ),
                            ?actions,
                          ],
                        ),
                      ),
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
