import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../discovery/discovery_controller.dart';
import 'profile_models.dart';
import '../photos/private_photo_access.dart';

// A root route keeps the member navigation out of the viewer, while retaining
// the router's session and approval guards. Never pass a snapshot of signed URLs.
class ProfileGalleryScreen extends ConsumerWidget {
  const ProfileGalleryScreen({
    super.key,
    required this.profileId,
    this.initialIndex = 0,
  });
  final String profileId;
  final int initialIndex;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Theme(
    data: AppTheme.dark.copyWith(
      scaffoldBackgroundColor: Colors.black,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
      ),
    ),
    child: ref
        .watch(profileDetailProvider(profileId))
        .when(
          loading: () => Scaffold(
            appBar: AppBar(
              leading: IconButton(
                tooltip: context.l10n.close,
                onPressed: () => _closeGallery(context, profileId),
                icon: const Icon(Icons.close),
              ),
            ),
            body: Center(
              child: CircularProgressIndicator(
                semanticsLabel: context.l10n.loading,
              ),
            ),
          ),
          error: (error, _) => Scaffold(
            appBar: AppBar(
              leading: IconButton(
                tooltip: context.l10n.close,
                onPressed: () => _closeGallery(context, profileId),
                icon: const Icon(Icons.close),
              ),
            ),
            body: SingleChildScrollView(
              child: FailureView(
                error: error,
                onRetry: () => ref.invalidate(profileDetailProvider(profileId)),
              ),
            ),
          ),
          data: (profile) => _Gallery(
            key: ValueKey(
              '${profile.id}:${profile.photoKeys.join('|')}:${profile.privatePhotoCount}',
            ),
            profile: profile,
            initialIndex: initialIndex,
          ),
        ),
  );
}

void _closeGallery(BuildContext context, String profileId, {int? index}) {
  if (context.canPop()) {
    context.pop(index);
  } else {
    context.go('/profile/$profileId');
  }
}

class _Gallery extends ConsumerStatefulWidget {
  const _Gallery({
    super.key,
    required this.profile,
    required this.initialIndex,
  });
  final ProfileDetail profile;
  final int initialIndex;
  @override
  ConsumerState<_Gallery> createState() => _GalleryState();
}

class _GalleryState extends ConsumerState<_Gallery> {
  late final int _start = widget.profile.galleryPhotoCount == 0
      ? 0
      : widget.initialIndex.clamp(0, widget.profile.galleryPhotoCount - 1);
  late int _index = _start;
  late final PageController _pages = PageController(initialPage: _start);
  late final _photoStates = List.generate(
    widget.profile.photoKeys.length,
    (_) => GlobalKey<_ZoomablePhotoState>(),
  );
  bool _zoomed = false;
  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _close() => _closeGallery(context, widget.profile.id, index: _index);
  void _move(int delta) => _pages.animateToPage(
    _index + delta,
    duration: const Duration(milliseconds: 220),
    curve: Curves.easeOut,
  );
  @override
  Widget build(BuildContext context) {
    final profile = widget.profile;
    final batch = PhotoBatch(profile.photoKeys, variant: 'display');
    final result = ref.watch(photoUrlsProvider(batch));
    final urls = result.asData?.value ?? {};
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: l10n.close,
          onPressed: _close,
          icon: const Icon(Icons.close),
        ),
        title: Text(
          profile.nickname,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: l10n.refresh,
            onPressed: () {
              ref.invalidate(profileDetailProvider(profile.id));
              ref.invalidate(photoUrlsProvider);
              PaintingBinding.instance.imageCache.clear();
              PaintingBinding.instance.imageCache.clearLiveImages();
            },
            icon: const Icon(Icons.refresh),
          ),
          if (_index < profile.photoKeys.length)
            IconButton(
              tooltip: _zoomed ? l10n.resetPhotoZoom : l10n.zoomPhoto,
              onPressed: () => _photoStates[_index].currentState?.toggleZoom(),
              icon: Icon(_zoomed ? Icons.zoom_out : Icons.zoom_in),
            ),
        ],
      ),
      body: profile.galleryPhotoCount == 0
          ? Center(child: Text(l10n.noPhoto))
          : Column(
              children: [
                Expanded(
                  child: PageView.builder(
                    key: const ValueKey('fullscreen-photo-pages'),
                    controller: _pages,
                    physics: _zoomed
                        ? const NeverScrollableScrollPhysics()
                        : const PageScrollPhysics(),
                    itemCount: profile.galleryPhotoCount,
                    onPageChanged: (index) => setState(() {
                      _index = index;
                      _zoomed = false;
                    }),
                    itemBuilder: (context, index) =>
                        index >= profile.photoKeys.length
                        ? PrivatePhotoAccess(profile: profile, gallery: true)
                        : _ZoomablePhoto(
                            key: _photoStates[index],
                            active: _index == index,
                            url:
                                urls['${profile.photoKeys[index]}/display.webp'],
                            loading: result.isLoading,
                            label:
                                '${profile.nickname}, ${l10n.photoPosition(index + 1, profile.galleryPhotoCount)}',
                            onRetry: () =>
                                ref.invalidate(photoUrlsProvider(batch)),
                            onZoomChanged: (zoomed) {
                              if (index == _index && zoomed != _zoomed) {
                                setState(() => _zoomed = zoomed);
                              }
                            },
                          ),
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            IconButton(
                              tooltip: l10n.previousPhoto,
                              onPressed: _index > 0 ? () => _move(-1) : null,
                              icon: const Icon(Icons.arrow_back),
                            ),
                            Expanded(
                              child: Semantics(
                                liveRegion: true,
                                child: Text(
                                  l10n.photoPosition(
                                    _index + 1,
                                    profile.galleryPhotoCount,
                                  ),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: Colors.white),
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: l10n.nextPhoto,
                              onPressed: _index < profile.galleryPhotoCount - 1
                                  ? () => _move(1)
                                  : null,
                              icon: const Icon(Icons.arrow_forward),
                            ),
                          ],
                        ),
                        if (_index < profile.photoKeys.length) ...[
                          const SizedBox(height: 4),
                          Text(
                            l10n.galleryHint,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: Colors.white70),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _ZoomablePhoto extends StatefulWidget {
  const _ZoomablePhoto({
    super.key,
    required this.active,
    required this.url,
    required this.loading,
    required this.label,
    required this.onZoomChanged,
    required this.onRetry,
  });
  final bool active, loading;
  final String? url;
  final String label;
  final ValueChanged<bool> onZoomChanged;
  final VoidCallback onRetry;
  @override
  State<_ZoomablePhoto> createState() => _ZoomablePhotoState();
}

class _ZoomablePhotoState extends State<_ZoomablePhoto> {
  final _transform = TransformationController();
  bool _zoomed = false;
  Offset? _tap;
  Size _size = Size.zero;
  @override
  void didUpdateWidget(covariant _ZoomablePhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.active && _zoomed) {
      _transform.value = Matrix4.identity();
      _zoomed = false;
    }
  }

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  void _reportZoom() {
    final zoomed = _transform.value.getMaxScaleOnAxis() > 1.01;
    if (zoomed != _zoomed) {
      _zoomed = zoomed;
      widget.onZoomChanged(zoomed);
    }
  }

  void toggleZoom() {
    if (_zoomed) {
      _transform.value = Matrix4.identity();
    } else {
      final point = _tap ?? Offset(_size.width / 2, _size.height / 2);
      _transform.value = Matrix4.diagonal3Values(2.5, 2.5, 1)
        ..setTranslationRaw(-point.dx * 1.5, -point.dy * 1.5, 0);
    }
    _reportZoom();
    _tap = null;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      _size = constraints.biggest;
      Widget unavailable() => Center(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.image_not_supported_outlined,
                  color: Colors.white70,
                  size: 40,
                ),
                const SizedBox(height: 12),
                Text(
                  context.l10n.noPhoto,
                  style: const TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: widget.onRetry,
                  child: Text(context.l10n.retry),
                ),
              ],
            ),
          ),
        ),
      );
      return GestureDetector(
        onDoubleTapDown: (details) => _tap = details.localPosition,
        onDoubleTap: toggleZoom,
        child: InteractiveViewer(
          transformationController: _transform,
          minScale: 1,
          maxScale: 4,
          panEnabled: _zoomed,
          onInteractionUpdate: (_) => _reportZoom(),
          onInteractionEnd: (_) => _reportZoom(),
          child: SizedBox.expand(
            child: widget.url == null
                ? widget.loading
                      ? Center(
                          child: CircularProgressIndicator(
                            semanticsLabel: context.l10n.loading,
                          ),
                        )
                      : unavailable()
                : Image.network(
                    widget.url!,
                    fit: BoxFit.contain,
                    semanticLabel: widget.label,
                    loadingBuilder: (context, child, progress) =>
                        progress == null
                        ? child
                        : Center(
                            child: CircularProgressIndicator(
                              semanticsLabel: context.l10n.loading,
                            ),
                          ),
                    errorBuilder: (_, _, _) => unavailable(),
                  ),
          ),
        ),
      );
    },
  );
}
