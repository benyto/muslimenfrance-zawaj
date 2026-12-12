import 'dart:convert';
import 'dart:io';
import 'dart:ui';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

abstract interface class AccountExport {
  Future<void> share(Map<String, dynamic> data, Rect origin);
  Future<void> clear();
}

final accountExportProvider = Provider<AccountExport>(
  (ref) => NativeAccountExport(),
);

class NativeAccountExport implements AccountExport {
  static const prefix = 'rencontre-data-';
  @override
  Future<void> share(Map<String, dynamic> data, Rect origin) async {
    final temp = await getTemporaryDirectory();
    final directory = await Directory(
      '${temp.path}/account-exports',
    ).create(recursive: true);
    final name =
        '$prefix${DateTime.now().toUtc().toIso8601String().replaceAll(':', '-')}.json';
    final file = File('${directory.path}/$name');
    try {
      await file.writeAsString(
        const JsonEncoder.withIndent('  ').convert(data),
        flush: true,
      );
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/json')],
          fileNameOverrides: [name],
          sharePositionOrigin: origin,
        ),
      );
    } finally {
      if (await file.exists()) await file.delete();
    }
  }

  @override
  Future<void> clear() async {
    final temp = await getTemporaryDirectory();
    final own = Directory('${temp.path}/account-exports');
    if (await own.exists()) await own.delete(recursive: true);
    // Android's share provider may create its own copy. Remove only our exports.
    final copies = Directory('${temp.path}/share_plus');
    if (await copies.exists()) {
      await for (final entity in copies.list(followLinks: false)) {
        if (entity is File && entity.uri.pathSegments.last.startsWith(prefix)) {
          await entity.delete();
        }
      }
    }
  }
}
