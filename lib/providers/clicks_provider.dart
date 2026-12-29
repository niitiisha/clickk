import 'dart:io';

import '../services/click_session.dart';

import 'package:flutter/foundation.dart';
import 'package:gal/gal.dart';

import '../services/photo_storage.dart';

/// NEW: CLICKS: the photos taken with Click
class ClicksProvider extends ChangeNotifier {
  final Future<PhotoStorage> _storage;
  final String? accountId;
  Future<List<File>> snapshot() async => (await _storage).list();
  ClicksProvider({this.accountId}) : _storage = ClickSession.open(accountId);
  bool _closed = false;
  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }

  void _notify() {
    if (!_closed) notifyListeners();
  }

  List<File> _clicks = [];
  bool _isLoading = false;

  List<File> get clicks => List.unmodifiable(_clicks);
  bool get isLoading => _isLoading;

  /// Newest photo, for the circle next to the shutter
  File? get latest => _clicks.isEmpty ? null : _clicks.first;

  Future<void> load() async {
    _isLoading = true;
    _notify();
    try {
      _clicks = await snapshot();
    } catch (e) {
      debugPrint('Could not load clicks');
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  /// Keeps a new photo in Your clicks and returns the stored file
  Future<File> add(File photo) async {
    final kept = await (await _storage).keepInApp(photo);
    _clicks = [kept, ..._clicks]; // Newest first, no folder re-read needed
    _notify();
    return kept;
  }

  Future<void> exportShot(File photo) async {
    await Gal.putImage(photo.path);
    await PhotoStorage.markSaved(photo);
  }

  Future<Set<String>> deleteSelected(List<File> photos) async {
    final storage = await _storage;
    final failed = <String>{};
    for (final photo in photos) {
      if (_closed) break;
      try {
        await storage.delete(photo);
      } catch (_) {
        failed.add(photo.path);
      }
    }
    await load();
    return failed;
  }

  Future<void> delete(File photo) async {
    await (await _storage).delete(photo);
    await load();
  }
}
