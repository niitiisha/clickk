import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// CHANGED: CLICKS: Click's own photo folder ("Your clicks")
class PhotoStorage {
  final String? accountId;
  final Directory? documents;
  final String session;
  const PhotoStorage({this.session = "", this.accountId, this.documents});

  static int _counter = 0; // Unique names within the same millisecond

  Future<Directory> _folder() async {
    final docs = documents ?? await getApplicationDocumentsDirectory();
    final owner = accountId;
    final root = owner == null
        ? docs.path
        : '${docs.path}/accounts/${Uri.encodeComponent(owner)}';
    final dir = Directory(
      session.isEmpty ? '$root/click_photos' : '$root/click_photos/$session',
    );
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// Copies a photo from the camera's temporary folder into Your clicks
  Future<File> keepInApp(File photo) async {
    final dir = await _folder();
    _counter++;
    final name = 'photo_${DateTime.now().millisecondsSinceEpoch}_$_counter.jpg';
    return photo.copy('${dir.path}/$name');
  }

  /// NEW: CLICKS: all clicks, newest first
  Future<List<File>> list() async {
    final dir = await _folder();
    final files = dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.toLowerCase().endsWith('.jpg'))
        .toList();
    files.sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
    return files;
  }

  static File _marker(File photo) => File('${photo.path}.saved');
  static Future<void> markSaved(File photo) async {
    await _marker(photo).create();
  }

  static bool wasSaved(File photo) => _marker(photo).existsSync();
  Future<void> delete(File photo) async {
    if (photo.parent.path != (await _folder()).path)
      throw ArgumentError('Outside current library');
    if (wasSaved(photo)) await _marker(photo).delete();
    if (await photo.exists()) await photo.delete();
  }
}
