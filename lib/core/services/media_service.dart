import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Helper pengambilan & kompresi foto (< 1 MB) sekaligus salin ke folder
/// dokumen aplikasi agar file foto tetap aman untuk draf SQLite offline.
class MediaService {
  MediaService({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;
  static const Uuid _uuid = Uuid();

  Future<File?> pickAndPersistPhoto(ImageSource source) async {
    final XFile? picked = await _picker.pickImage(
      source: source,
      maxWidth: 1080,
      imageQuality: 75,
    );

    if (picked == null) {
      return null;
    }

    final docsDir = await getApplicationDocumentsDirectory();
    final photosDir = Directory(p.join(docsDir.path, 'draft_photos'));
    if (!photosDir.existsSync()) {
      await photosDir.create(recursive: true);
    }

    final ext = p.extension(picked.path).isNotEmpty
        ? p.extension(picked.path)
        : '.jpg';
    final targetPath = p.join(photosDir.path, '${_uuid.v4()}$ext');
    return File(picked.path).copy(targetPath);
  }

  bool fileExists(String? path) {
    if (path == null || path.trim().isEmpty) {
      return false;
    }
    return File(path).existsSync();
  }
}
