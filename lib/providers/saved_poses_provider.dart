import 'dart:io';

import 'package:flutter/foundation.dart';

import '../services/pose_storage.dart';

class SavedPosesProvider extends ChangeNotifier {
  List<File> _poses = [];
  bool _isLoading = false;

  List<File> get poses => List.unmodifiable(_poses);
  bool get isLoading => _isLoading;

  Future<void> load() async {
    _isLoading = true;
    notifyListeners();

    try {
      _poses = await PoseStorage.list();
    } catch (e) {
      debugPrint('Could not load saved poses: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<int> importPaths(List<String> paths) async {
    var added = 0;
    for (final path in paths) {
      try {
        await PoseStorage.importFile(path);
        added++;
      } catch (e) {
        debugPrint('Could not import pose: $e');
      }
    }
    await load();
    return added;
  }

  Future<bool> containsSameImage(
    File candidate, {
    Iterable<File> additional = const [],
  }) => PoseStorage.containsSameImage(candidate, additional: additional);

  // FIX: Return the saved file so the screen can use file.path.
  Future<File> addFromLink(String link) async {
    final file = await PoseStorage.saveFromLink(link);
    await load();
    return file;
  }

  // Keep the delete action used by the Saved poses viewer.
  Future<void> delete(File pose) async {
    await PoseStorage.delete(pose);
    await load();
  }
}
