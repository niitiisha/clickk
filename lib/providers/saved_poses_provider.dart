import '../services/pose_upload.dart';

import 'dart:io';
import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import '../services/pose_sync.dart';

import 'package:flutter/foundation.dart';

import '../services/pose_storage.dart';

class SavedPosesProvider extends ChangeNotifier {
  final PoseStorage _storage;
  SavedPosesProvider({String? accountId, Directory? documents})
    : _storage = PoseStorage(accountId: accountId, documents: documents);
  bool get canImportLinks => _storage.accountId != null;
  String get collectionKey => canImportLinks
      ? 'account.${_storage.accountId}.click.poseFolders.v1'
      : 'click.poseFolders.v1';
  int version = 0, _generation = 0;
  bool quotaConflict = false;
  bool failed = false, running = false;
  Future<void> sync() async {
    if (!canImportLinks || _closed) return;
    _generation++;
    if (running) return;
    running = true;
    while (!_closed) {
      final g = _generation;
      try {
        await syncLibrary(
          _storage,
          collectionKey,
          () => !_closed && g == _generation,
        );
        _poses = await _storage.list();
        version++;
        quotaConflict = false;
        failed = false;
      } on PoseLimitReached {
        quotaConflict = true;
        failed = true;
      } catch (_) {
        failed = true;
      }
      if (g == _generation) break;
    }
    running = false;
    _notify();
  }

  bool _closed = false;
  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }

  void _notify() {
    if (!_closed) notifyListeners();
  }

  List<File> _poses = [];
  bool _isLoading = false;

  List<File> get poses => List.unmodifiable(_poses);
  bool get isLoading => _isLoading;

  Future<void> load() async {
    _isLoading = true;
    _notify();

    try {
      _poses = await _storage.list();
      unawaited(sync());
    } catch (e) {
      debugPrint('Could not load saved poses');
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  static const guestLimit = 6;
  int get limit => canImportLinks ? accountPoseLimit : guestLimit;
  bool get full => _poses.length >= limit;
  bool get canCreateCollections => _storage.accountId != null;
  Future<void> _imports = Future.value();
  Future<int> importPaths(List<String> paths) {
    final task = _imports.then((_) => _import(paths));
    _imports = task.then<void>((_) {}, onError: (Object _) {});
    return task;
  }

  Future<int> _import(List<String> paths) async {
    final remaining = limit - (await _storage.list()).length;
    var added = 0;
    for (final path in paths) {
      if (added >= remaining) break;
      try {
        await _storage.importFile(path);
        added++;
      } catch (e) {
        debugPrint('Could not import pose');
      }
    }
    await load();
    return added;
  }

  Future<bool> containsSameImage(
    File candidate, {
    Iterable<File> additional = const [],
  }) => _storage.containsSameImage(candidate, additional: additional);

  // FIX: Return the saved file so the screen can use file.path.
  Future<File> addFromLink(String link) {
    final task = _imports.then((_) => _addLink(link));
    _imports = task.then<void>((_) {}, onError: (Object _) {});
    return task;
  }

  Future<File> _addLink(String link) async {
    if ((await _storage.list()).length >= limit) throw const PoseLimitReached();
    if (!canImportLinks) throw StateError('Sign in to import links');
    final file = await _storage.saveFromLink(link);
    await load();
    return file;
  }

  // Keep the delete action used by the Saved poses viewer.
  Future<void> delete(File pose) async {
    if (canImportLinks) {
      final prefs = await SharedPreferences.getInstance();
      final key = '$collectionKey.deleted';
      _generation++;
      if (!await prefs.setStringList(key, [
        ...?prefs.getStringList(key),
        pose.uri.pathSegments.last,
      ]))
        throw StateError('Could not record deletion');
    }
    await _storage.delete(pose);
    await load();
  }
}
