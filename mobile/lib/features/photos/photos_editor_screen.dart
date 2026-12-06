import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers.dart';
import '../../core/widgets/common.dart';
import 'photos_editor.dart';

class PhotosEditorScreen extends ConsumerStatefulWidget {
  const PhotosEditorScreen({super.key});
  @override
  ConsumerState<PhotosEditorScreen> createState() => _PhotosEditorScreenState();
}

class _PhotosEditorScreenState extends ConsumerState<PhotosEditorScreen> {
  bool _busy = false;
  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(myProfileProvider).asData?.value;
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.l10n.editPhotos),
          automaticallyImplyLeading: !_busy,
        ),
        body: profile == null
            ? const SizedBox.shrink()
            : SingleChildScrollView(
                child: PageBody(
                  child: PhotosEditor(
                    profileId: profile.id,
                    enabled: true,
                    onBusy: (busy) {
                      if (mounted) setState(() => _busy = busy);
                    },
                  ),
                ),
              ),
      ),
    );
  }
}
