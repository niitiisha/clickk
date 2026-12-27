import 'dart:io';

import 'package:flutter/foundation.dart';

import '../services/photo_storage.dart';

/// NEW: CLICKS: the photos taken with Click
class ClicksProvider extends ChangeNotifier {
  List<File> _clicks = [];
  bool _isLoading = false;

  List<File> get clicks => List.unmodifiable(_clicks);
  bool get isLoading => _isLoading;

  /// Newest photo, for the circle next to the shutter
  File? get latest => _clicks.isEmpty ? null : _clicks.first;

  Future<void> load() async {
    _isLoading = true;
    notifyListeners();
    try {
      _clicks = await PhotoStorage.list();
    } catch (e) {
      debugPrint('Could not load clicks: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Keeps a new photo in Your clicks and returns the stored file
  Future<File> add(File photo) async {
    final kept = await PhotoStorage.keepInApp(photo);
    _clicks = [kept, ..._clicks]; // Newest first, no folder re-read needed
    notifyListeners();
    return kept;
  }

  Future<void> delete(File photo) async {
    await PhotoStorage.delete(photo);
    await load();
  }
}
