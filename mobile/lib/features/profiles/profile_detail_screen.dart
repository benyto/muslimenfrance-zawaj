import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../discovery/discovery_controller.dart';
import '../discovery/discovery_screen.dart';
import 'profile_attributes_view.dart';
import 'profile_models.dart';
import 'profile_section.dart';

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
          data: (profile) => SingleChildScrollView(
            child: PageBody(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (profile.photoKeys.isNotEmpty) ...[
                    _ProfilePhotos(
                      key: ValueKey(profile.photoKeys.join('|')),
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
                  const SizedBox(height: 24),
                  if (profile.privatePhotoCount > 0)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 20),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: context.appColors.soft,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.lock_outline,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                context.l10n.privatePhotoCount(
                                  profile.privatePhotoCount,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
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

class _ProfilePhotos extends ConsumerStatefulWidget {
  const _ProfilePhotos({super.key, required this.profile});
  final ProfileDetail profile;
  @override
  ConsumerState<_ProfilePhotos> createState() => _ProfilePhotosState();
}

class _ProfilePhotosState extends ConsumerState<_ProfilePhotos> {
  final _pages = PageController();
  int _index = 0;
  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    final index = await context.push<int>(
      '/profile/${widget.profile.id}/photos?index=$_index',
    );
    if (mounted &&
        index != null &&
        index >= 0 &&
        index < widget.profile.photoKeys.length) {
      _pages.jumpToPage(index);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.profile;
    final urls =
        ref
            .watch(
              photoUrlsProvider(
                PhotoBatch(profile.photoKeys, variant: 'display'),
              ),
            )
            .asData
            ?.value ??
        {};
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: AspectRatio(
            aspectRatio: .9,
            child: Stack(
              fit: StackFit.expand,
              children: [
                PageView.builder(
                  key: const ValueKey('profile-photo-carousel'),
                  controller: _pages,
                  itemCount: profile.photoKeys.length,
                  onPageChanged: (index) => setState(() => _index = index),
                  itemBuilder: (context, index) => Semantics(
                    button: true,
                    label: context.l10n.openPhoto(index + 1),
                    child: GestureDetector(
                      key: ValueKey('profile-photo-$index'),
                      onTap: _open,
                      child: MemberPhoto(
                        url: urls['${profile.photoKeys[index]}/display.webp'],
                        label: profile.nickname,
                      ),
                    ),
                  ),
                ),
                PositionedDirectional(
                  top: 12,
                  end: 12,
                  child: IconButton.filled(
                    tooltip: context.l10n.openGallery,
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black54,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _open,
                    icon: const Icon(Icons.fullscreen),
                  ),
                ),
                PositionedDirectional(
                  bottom: 12,
                  end: 12,
                  child: IgnorePointer(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        context.l10n.photoPosition(
                          _index + 1,
                          profile.photoKeys.length,
                        ),
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (profile.photoKeys.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 4,
              children: [
                for (var index = 0; index < profile.photoKeys.length; index++)
                  Semantics(
                    selected: _index == index,
                    child: IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: context.l10n.openPhoto(index + 1),
                      onPressed: () => _pages.animateToPage(
                        index,
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOut,
                      ),
                      icon: Icon(
                        _index == index ? Icons.circle : Icons.circle_outlined,
                        size: 9,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
