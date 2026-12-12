import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/origin_flags.dart';
import '../discovery/discovery_controller.dart';
import '../discovery/discovery_screen.dart';
import 'profile_models.dart';
import '../photos/private_photo_access.dart';

class ProfilePhotos extends ConsumerStatefulWidget {
  const ProfilePhotos({super.key, required this.profile});
  final ProfileDetail profile;
  @override
  ConsumerState<ProfilePhotos> createState() => _ProfilePhotosState();
}

class _ProfilePhotosState extends ConsumerState<ProfilePhotos> {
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
        index < widget.profile.galleryPhotoCount) {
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
                  itemCount: profile.galleryPhotoCount,
                  onPageChanged: (index) => setState(() => _index = index),
                  itemBuilder: (context, index) =>
                      index >= profile.photoKeys.length
                      ? PrivatePhotoAccess(profile: profile, gallery: true)
                      : Semantics(
                          button: true,
                          label: context.l10n.openPhoto(index + 1),
                          child: GestureDetector(
                            key: ValueKey('profile-photo-$index'),
                            onTap: _open,
                            child: MemberPhoto(
                              url:
                                  urls['${profile.photoKeys[index]}/display.webp'],
                              label: profile.nickname,
                            ),
                          ),
                        ),
                ),
                PositionedDirectional(
                  top: 12,
                  start: 12,
                  end: 72,
                  child: Align(
                    alignment: AlignmentDirectional.topStart,
                    child: OriginFlags(codes: profile.origins),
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
                          profile.galleryPhotoCount,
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
        if (profile.galleryPhotoCount > 1)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 4,
              children: [
                for (var index = 0; index < profile.galleryPhotoCount; index++)
                  Semantics(
                    selected: _index == index,
                    child: IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: index >= profile.photoKeys.length
                          ? '${context.l10n.privatePhotoCount(1)} · ${context.l10n.photoPosition(index + 1, profile.galleryPhotoCount)}'
                          : context.l10n.openPhoto(index + 1),
                      onPressed: () => _pages.animateToPage(
                        index,
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOut,
                      ),
                      icon: Icon(
                        index >= profile.photoKeys.length
                            ? (_index == index
                                  ? Icons.lock
                                  : Icons.lock_outline)
                            : (_index == index
                                  ? Icons.circle
                                  : Icons.circle_outlined),
                        size: index >= profile.photoKeys.length ? 14 : 9,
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
