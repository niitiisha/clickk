import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// CHANGED: CLICKS: Click's own photo folder ("Your clicks")
class PhotoStorage {
  static int _counter = 0; // Unique names within the same millisecond

  static Future<Directory> _folder() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/click_photos');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// Copies a photo from the camera's temporary folder into Your clicks
  static Future<File> keepInApp(File photo) async {
    final dir = await _folder();
    _counter++;
    final name = 'photo_${DateTime.now().millisecondsSinceEpoch}_$_counter.jpg';
    return photo.copy('${dir.path}/$name');
  }

  /// NEW: CLICKS: all clicks, newest first
  static Future<List<File>> list() async {
    final dir = await _folder();
    final files = dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.toLowerCase().endsWith('.jpg'))
        .toList();
    files.sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
    return files;
  }

  /// NEW: CLICKS
  static Future<void> delete(File photo) async {
    if (await photo.exists()) await photo.delete();
  }
}
