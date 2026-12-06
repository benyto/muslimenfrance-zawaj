import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract interface class PhotoPicker {
  Future<XFile?> pick(String profileId, {required bool camera});
  Future<XFile?> recovered(String profileId);
}

final photoPickerProvider = Provider<PhotoPicker>(
  (ref) => throw StateError('Photo picker unavailable'),
);

class NativePhotoPicker implements PhotoPicker {
  NativePhotoPicker(this.storage, {ImagePicker? picker})
    : picker = picker ?? ImagePicker();
  final SharedPreferences storage;
  final ImagePicker picker;
  static const _ownerKey = 'rencontre.photo-picker-owner';
  XFile? _recovered;
  String? _recoveredOwner;
  // Called at startup; never upload recovered files without confirmation.
  Future<void> restoreLostSelection() async {
    if (!Platform.isAndroid) return;
    final owner = storage.getString(_ownerKey);
    final result = await picker.retrieveLostData();
    await storage.remove(_ownerKey);
    if (owner != null && result.files?.isNotEmpty == true) {
      _recovered = result.files!.first;
      _recoveredOwner = owner;
    }
  }

  @override
  Future<XFile?> recovered(String profileId) async {
    final file = _recoveredOwner == profileId ? _recovered : null;
    _recovered = null;
    _recoveredOwner = null;
    return file;
  }

  @override
  Future<XFile?> pick(String profileId, {required bool camera}) async {
    await storage.setString(_ownerKey, profileId);
    try {
      return await picker.pickImage(
        source: camera ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 2560,
        maxHeight: 2560,
        imageQuality: 90,
        requestFullMetadata: false,
      );
    } finally {
      await storage.remove(_ownerKey);
    }
  }
}
