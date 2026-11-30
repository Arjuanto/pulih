import 'dart:io';

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path/path.dart' as p;

/// Re-encodes a photo as JPEG at a sane size and drops EXIF metadata.
///
/// The returned file is temporary; callers delete it after the report store
/// has copied it into durable storage.
Future<File> preparePhoto(String sourcePath) async {
  final source = File(sourcePath);
  if (!await source.exists() || await source.length() == 0) {
    throw const FileSystemException('Foto kosong.');
  }
  final target = p.join(
    source.parent.path,
    '${p.basenameWithoutExtension(source.path)}-'
    '${DateTime.now().microsecondsSinceEpoch}.pulih.jpg',
  );
  final result = await FlutterImageCompress.compressAndGetFile(
    source.path,
    target,
    quality: 82,
    minWidth: 1600,
    minHeight: 1600,
    keepExif: false,
    format: CompressFormat.jpeg,
  );
  if (result == null) {
    throw const FileSystemException('Foto gagal diproses.');
  }

  return File(result.path);
}
