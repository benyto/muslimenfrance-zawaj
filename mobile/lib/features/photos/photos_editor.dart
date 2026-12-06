import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../app/providers.dart';
import '../../core/network/app_failure.dart';
import '../../core/widgets/common.dart';
import '../discovery/discovery_controller.dart';
import '../discovery/discovery_screen.dart';
import '../profiles/profile_section.dart';
import 'photo_picker.dart';
import 'photo_repository.dart';

class PhotosEditor extends ConsumerStatefulWidget {
  const PhotosEditor({
    super.key,
    required this.profileId,
    required this.enabled,
    required this.onBusy,
  });
  final String profileId;
  final bool enabled;
  final ValueChanged<bool> onBusy;
  @override
  ConsumerState<PhotosEditor> createState() => _PhotosEditorState();
}

class _PhotosEditorState extends ConsumerState<PhotosEditor> {
  bool _busy = false;
  AppFailure? _error;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _recover());
  }

  Future<void> _recover() async {
    try {
      final file = await ref
          .read(photoPickerProvider)
          .recovered(widget.profileId);
      if (!mounted || file == null) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(context.l10n.recoveredPhotoTitle),
          content: Text(context.l10n.recoveredPhotoBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(context.l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(context.l10n.addPhoto),
            ),
          ],
        ),
      );
      if (confirmed == true && mounted) await _run(() => _upload(file));
    } catch (error) {
      if (mounted) setState(() => _error = AppFailure.from(error));
    }
  }

  Future<void> _upload(XFile file) async {
    final identity = ref.read(authStateProvider).asData?.value?.id;
    if (await file.length() > maxPhotoBytes) {
      throw const AppFailure(FailureKind.photoTooLarge);
    }
    final bytes = await file.readAsBytes();
    if (!mounted ||
        identity == null ||
        ref.read(authStateProvider).asData?.value?.id != identity) {
      return;
    }
    await ref
        .read(photoRepositoryProvider)
        .upload(bytes, file.name.isEmpty ? 'profile-photo.jpg' : file.name);
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy || !widget.enabled) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    widget.onBusy(true);
    try {
      await action();
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
          () => _error =
              error.code.toLowerCase().contains('denied') ||
                  error.code.toLowerCase().contains('access')
              ? const AppFailure(FailureKind.photoPermission)
              : AppFailure.from(error),
        );
      }
    } catch (error) {
      if (mounted) setState(() => _error = AppFailure.from(error));
    } finally {
      if (mounted) {
        // A lost response can follow a completed mutation. Re-read before any
        // user-initiated retry instead of sending the mutation again automatically.
        ref.invalidate(ownedPhotosProvider(widget.profileId));
        ref.invalidate(profileDetailProvider(widget.profileId));
        ref.invalidate(photoUrlsProvider);
        PaintingBinding.instance.imageCache.clear();
        setState(() => _busy = false);
        widget.onBusy(false);
      }
    }
  }

  Future<void> _pick(bool camera) => _run(() async {
    final identity = ref.read(authStateProvider).asData?.value?.id;
    final file = await ref
        .read(photoPickerProvider)
        .pick(widget.profileId, camera: camera);
    if (!mounted ||
        file == null ||
        ref.read(authStateProvider).asData?.value?.id != identity) {
      return;
    }
    await _upload(file);
  });
  Future<void> _delete(ProfilePhoto photo) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.deletePhoto),
        content: Text(context.l10n.deletePhotoBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l10n.deletePhoto),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await _run(() => ref.read(photoRepositoryProvider).delete(photo.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final result = ref.watch(ownedPhotosProvider(widget.profileId));
    return ProfileSection(
      title: l10n.myPhotos,
      icon: Icons.photo_library_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.photoEditingHint),
          const SizedBox(height: 12),
          if (_error != null) ...[
            InlineError(message: _error!.message(l10n)),
            const SizedBox(height: 12),
          ],
          if (_busy) ...[
            LinearProgressIndicator(semanticsLabel: l10n.loading),
            const SizedBox(height: 12),
          ],
          result.when(
            loading: () => Center(
              child: CircularProgressIndicator(semanticsLabel: l10n.loading),
            ),
            error: (error, _) => FailureView(
              error: error,
              onRetry: () =>
                  ref.invalidate(ownedPhotosProvider(widget.profileId)),
            ),
            data: (photos) {
              final batch = PhotoBatch(photos.map((photo) => photo.storageKey));
              final urls =
                  ref.watch(photoUrlsProvider(batch)).asData?.value ?? {};
              final canEdit = widget.enabled && !_busy && !result.isLoading;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l10n.photoCount(photos.length)),
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final columns =
                          constraints.maxWidth < 280 ||
                              MediaQuery.textScalerOf(context).scale(16) >= 24
                          ? 1
                          : 2;
                      final width =
                          (constraints.maxWidth - (columns - 1) * 12) / columns;
                      return Wrap(
                        spacing: 12,
                        runSpacing: 16,
                        children: [
                          for (var index = 0; index < photos.length; index++)
                            SizedBox(
                              width: width,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: AspectRatio(
                                      aspectRatio: 1,
                                      child: GestureDetector(
                                        onTap: canEdit
                                            ? () => context.push(
                                                '/profile/${widget.profileId}/photos?index=$index',
                                              )
                                            : null,
                                        child: MemberPhoto(
                                          url:
                                              urls['${photos[index].storageKey}/thumb.webp'],
                                          label: l10n.openPhoto(index + 1),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    switch (photos[index].status) {
                                      'approved' => l10n.photoApproved,
                                      'pending' => l10n.photoPending,
                                      'rejected' => l10n.photoRejected,
                                      _ => l10n.unknownStatus,
                                    },
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: DropdownButton<String>(
                                          key: ValueKey(
                                            'photo-visibility-${photos[index].id}',
                                          ),
                                          isExpanded: true,
                                          value:
                                              photos[index].visibility ==
                                                  'public'
                                              ? 'public'
                                              : 'private',
                                          items: [
                                            DropdownMenuItem(
                                              value: 'private',
                                              child: Text(l10n.photoPrivate),
                                            ),
                                            DropdownMenuItem(
                                              value: 'public',
                                              child: Text(l10n.photoPublic),
                                            ),
                                          ],
                                          onChanged: !canEdit
                                              ? null
                                              : (value) {
                                                  if (value != null &&
                                                      value !=
                                                          photos[index]
                                                              .visibility) {
                                                    _run(
                                                      () => ref
                                                          .read(
                                                            photoRepositoryProvider,
                                                          )
                                                          .setVisibility(
                                                            photos[index].id,
                                                            value,
                                                          ),
                                                    );
                                                  }
                                                },
                                        ),
                                      ),
                                      IconButton(
                                        key: ValueKey(
                                          'delete-photo-${photos[index].id}',
                                        ),
                                        tooltip: l10n.deletePhoto,
                                        onPressed: canEdit
                                            ? () => _delete(photos[index])
                                            : null,
                                        icon: const Icon(Icons.delete_outline),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  if (photos.length >= maxProfilePhotos)
                    Text(l10n.photoLimit)
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          key: const ValueKey('add-photo-library'),
                          onPressed: canEdit ? () => _pick(false) : null,
                          icon: const Icon(Icons.photo_library_outlined),
                          label: Text(l10n.photoLibrary),
                        ),
                        OutlinedButton.icon(
                          key: const ValueKey('add-photo-camera'),
                          onPressed: canEdit ? () => _pick(true) : null,
                          icon: const Icon(Icons.camera_alt_outlined),
                          label: Text(l10n.photoCamera),
                        ),
                      ],
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
