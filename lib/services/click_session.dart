import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import 'photo_storage.dart';

/// A login/logout starts a fresh gallery. Refreshing a token does not.
class ClickSession {
  static const key = 'click.activeGallery.v1';
  static List<File> _approved = [];
  static String? _from;
  static String owner(String? id) => id ?? 'guest';

  static void approve(String? id, List<File> files) {
    _from = owner(id);
    _approved = List.of(files);
  }

  static void cancel() {
    _from = null;
    _approved = [];
  }

  static Future<PhotoStorage> open(String? id, {Directory? documents}) async {
    final prefs = await SharedPreferences.getInstance();
    final previous = prefs.getStringList(key);
    final current = owner(id);
    final switched = previous != null && previous.first != current;
    final session = switched
        ? DateTime.now().microsecondsSinceEpoch.toString()
        : previous?.last ?? '';
    final cleanup = switched && _from == previous.first ? _approved : <File>[];
    if (switched) cancel();
    if (previous == null || switched) {
      if (!await prefs.setStringList(key, [current, session]))
        throw StateError('Gallery unavailable');
    }
    if (cleanup.isNotEmpty) {
      final old = PhotoStorage(
        accountId: previous!.first == 'guest' ? null : previous.first,
        documents: documents,
        session: previous.last,
      );
      for (final file in cleanup) {
        try {
          await old.delete(file);
        } on FileSystemException {
          /* Never expose the previous session on cleanup failure. */
        }
      }
    }
    return PhotoStorage(accountId: id, documents: documents, session: session);
  }
}
