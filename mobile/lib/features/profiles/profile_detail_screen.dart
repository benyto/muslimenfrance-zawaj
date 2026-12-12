import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/origin_flags.dart';
import 'profile_attributes_view.dart';
import 'profile_models.dart';
import 'profile_section.dart';
import 'profile_completion.dart';
import 'profile_photos.dart';
import '../relationships/relationship_controls.dart';
import '../discovery/discovery_controller.dart';
import '../photos/photo_access_controller.dart';
import '../messaging/profile_discussion.dart';

class ProfileDetailScreen extends ConsumerWidget {
  const ProfileDetailScreen({super.key, required this.profileId});
  final String profileId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ownState = ref.watch(myProfileProvider);
    final own = ownState.hasValue && ownState.value?.id == profileId
        ? ownState.value
        : null;
    final result = ref.watch(profileDetailProvider(profileId));
    final pendingAccess = own == null
        ? 0
        : (ref.watch(myPhotoAccessProvider).asData?.value ?? [])
              .where((row) => row.status == 'pending')
              .length;
    return Scaffold(
      appBar: AppBar(
        actions: [
          if (own == null && result.hasValue)
            RelationshipControls(peerId: profileId),
          if (own != null)
            IconButton(
              key: const ValueKey('manage-photo-access'),
              tooltip: context.l10n.photoAccessTitle,
              onPressed: () => context.push('/photo-access'),
              icon: Badge(
                isLabelVisible: pendingAccess > 0,
                label: Text(pendingAccess > 99 ? '99+' : '$pendingAccess'),
                child: const Icon(Icons.lock_person_outlined),
              ),
            ),
          IconButton(
            tooltip: context.l10n.refresh,
            onPressed: () {
              ref.invalidate(profileDetailProvider(profileId));
              ref.invalidate(photoUrlsProvider);
              ref.invalidate(myPhotoAccessProvider);
              PaintingBinding.instance.imageCache.clear();
              PaintingBinding.instance.imageCache.clearLiveImages();
            },
            icon: const Icon(Icons.refresh),
          ),
        ],
        title: Text(
          own == null ? context.l10n.profileDetails : context.l10n.profileTitle,
        ),
      ),
      bottomNavigationBar: own == null
          ? null
          : _OwnProfileActions(
              profile: own,
              photoCount: result.asData?.value.photoKeys.length,
            ),
      body: result.when(
        loading: () => Center(
          child: CircularProgressIndicator(
            semanticsLabel: context.l10n.loading,
          ),
        ),
        error: (error, _) => FailureView(
          error: error,
          onRetry: () => ref.invalidate(profileDetailProvider(profileId)),
        ),
        data: (profile) => SingleChildScrollView(
          child: PageBody(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (own != null && !own.isApproved)
                  _OwnProfileStatus(profile: own),
                if (own?.hasPendingTexts == true)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Text(context.l10n.pendingTexts),
                  ),
                if (profile.galleryPhotoCount > 0) ...[
                  ProfilePhotos(
                    key: ValueKey(
                      '${profile.photoKeys.join('|')}:${profile.privatePhotoCount}',
                    ),
                    profile: profile,
                  ),
                  const SizedBox(height: 24),
                ],
                Text(
                  profile.nickname,
                  style: Theme.of(context).textTheme.headlineLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  context.l10n.yearsOld(profile.age),
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: context.appColors.muted,
                  ),
                ),
                if (profile.city?.isNotEmpty == true)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 20,
                          color: context.appColors.muted,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            profile.city!,
                            style: TextStyle(color: context.appColors.muted),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (profile.photoKeys.isEmpty && profile.origins.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: OriginFlags(codes: profile.origins),
                    ),
                  ),
                if (own == null &&
                    ownState.asData?.value?.isApproved == true) ...[
                  const SizedBox(height: 16),
                  ProfileDiscussion(
                    profileId: profile.id,
                    filled: true,
                    actionKey: const ValueKey('message-member'),
                  ),
                ],
                const SizedBox(height: 24),
                if (profile.bio?.trim().isNotEmpty == true)
                  ProfileSection(
                    title: context.l10n.aboutMember,
                    icon: Icons.format_quote,
                    child: Text(
                      profile.bio!,
                      style: Theme.of(
                        context,
                      ).textTheme.bodyLarge?.copyWith(height: 1.65),
                    ),
                  ),
                if (profile.lookingFor?.trim().isNotEmpty == true)
                  ProfileSection(
                    title: context.l10n.memberLookingFor,
                    icon: Icons.favorite_outline,
                    child: Text(
                      profile.lookingFor!,
                      style: Theme.of(
                        context,
                      ).textTheme.bodyLarge?.copyWith(height: 1.65),
                    ),
                  ),
                ProfileAttributesView(
                  value: profile.attributes,
                  origins: profile.origins,
                  languages: profile.languages,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OwnProfileStatus extends StatelessWidget {
  const _OwnProfileStatus({required this.profile});
  final MemberProfile profile;
  @override
  Widget build(BuildContext context) => ProfileSection(
    icon: Icons.verified_user_outlined,
    title: switch (profile.status) {
      'pending' => context.l10n.pendingTitle,
      'rejected' => context.l10n.rejectedTitle,
      'disabled' => context.l10n.disabledTitle,
      _ => context.l10n.unknownStatus,
    },
    child: Text(switch (profile.status) {
      'pending' => context.l10n.pendingBody,
      'rejected' => context.l10n.rejectedBody,
      'disabled' => context.l10n.disabledBody,
      _ => context.l10n.unknownStatus,
    }),
  );
}

class _OwnProfileActions extends StatelessWidget {
  const _OwnProfileActions({required this.profile, required this.photoCount});
  final MemberProfile profile;
  final int? photoCount;
  @override
  Widget build(BuildContext context) {
    final percent = photoCount == null
        ? null
        : computeProfileCompletion(profile, photoCount!);
    return DecoratedBox(
      key: const ValueKey('own-profile-actions'),
      decoration: BoxDecoration(
        color: context.appColors.raised,
        border: Border(
          top: BorderSide(
            color: context.appColors.border.withValues(alpha: .25),
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (percent != null && percent < profileCompletionThreshold) ...[
                Text(
                  context.l10n.profileCompletion(percent),
                  key: const ValueKey('profile-completion'),
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: percent / 100,
                  semanticsLabel: context.l10n.profileCompletion(percent),
                ),
                const SizedBox(height: 12),
              ],
              OverflowBar(
                spacing: 8,
                overflowSpacing: 8,
                alignment: MainAxisAlignment.spaceEvenly,
                children: [
                  FilledButton.icon(
                    key: const ValueKey('edit-my-profile'),
                    icon: const Icon(Icons.edit_outlined),
                    label: Text(context.l10n.editProfile),
                    onPressed: () => context.push('/profile/edit'),
                  ),
                  OutlinedButton.icon(
                    key: const ValueKey('edit-profile-photos'),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: Text(context.l10n.editPhotos),
                    onPressed: () => context.push('/profile/photos/edit'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
