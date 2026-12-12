import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/widgets/common.dart';
import '../../app/providers.dart';
import '../profiles/profile_list.dart';
import 'relationship_repository.dart';
import 'relationship_controller.dart';
import 'relationship_controls.dart';

class SavedProfilesScreen extends ConsumerWidget {
  const SavedProfilesScreen({super.key, this.ignored = false});
  final bool ignored;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = savedProfilesProvider(ignored);
    final rows = ref.watch(provider);
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(ignored ? l.ignoredProfiles : l.favorites),
        actions: [
          IconButton(
            tooltip: l.refresh,
            onPressed: () => ref.invalidate(provider),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: rows.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) =>
            FailureView(error: e, onRetry: () => ref.invalidate(provider)),
        data: (items) => !ignored
            ? _FavoriteProfiles(items: items)
            : RefreshIndicator(
                onRefresh: () async {
                  ref.invalidate(provider);
                  await ref.read(provider.future);
                },
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (ignored)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Text(l.ignoreHint),
                      ),
                    if (items.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(32),
                        child: Text(
                          ignored ? l.noIgnoredProfiles : l.noFavorites,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    for (final item in items)
                      ListTile(
                        leading: Icon(
                          ignored
                              ? Icons.person_off_outlined
                              : Icons.favorite_border,
                        ),
                        title: Text(item.nickname),
                        onTap: () => context.push('/profile/${item.id}'),
                        trailing: RelationshipControls(
                          peerId: item.id,
                          showFavorite: !ignored,
                        ),
                      ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _FavoriteProfiles extends ConsumerWidget {
  const _FavoriteProfiles({required this.items});
  final List<SavedProfile> items;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Favorites RPC provides the authorized thumbnail and city. Member detail
    // fills age/origins without broadening access to raw profile records.
    final previews = items.map((item) {
      final detail = ref.watch(profileDetailProvider(item.id)).asData?.value;
      return ProfileListItem(
        id: item.id,
        nickname: item.nickname,
        city: detail?.city ?? item.city,
        photoKey: detail == null ? item.photoKey : detail.photoKeys.firstOrNull,
        age: detail?.age,
        origins: detail?.origins ?? const [],
      );
    }).toList();
    return RefreshIndicator(
      onRefresh: () async {
        for (final item in items) {
          ref.invalidate(profileDetailProvider(item.id));
        }
        ref.invalidate(savedProfilesProvider(false));
        await ref.read(savedProfilesProvider(false).future);
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  Expanded(
                    child: Text(context.l10n.profileCount(items.length)),
                  ),
                  const ProfileLayoutSwitch(),
                ],
              ),
            ),
          ),
          if (items.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: Text(context.l10n.noFavorites)),
            )
          else
            ProfileResultsSliver(
              items: previews,
              actions: (item) => RelationshipControls(peerId: item.id),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }
}
