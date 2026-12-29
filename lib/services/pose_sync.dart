import 'pose_upload.dart';

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'pose_storage.dart';

typedef Data = Map<String, dynamic>;

Set<String> _ids(dynamic values) => Set<String>.from(values ?? []);
bool validPose(String id) =>
    RegExp(r'^pose_[0-9_]+\.(jpg|jpeg|png|webp|gif|heic)$').hasMatch(id);

// Apply only edits made since this phone's last successful sync.
Data mergeLibrary(Data base, Data local, Data remote, Set<String> deleted) {
  Set<String> merge(Set<String> b, Set<String> l, Set<String> r) =>
      r.difference(b.difference(l)).union(l.difference(b));
  final poses = _ids(remote['poses'])
      .union(_ids(local['poses']).difference(_ids(base['poses'])))
      .difference(deleted);
  if (!poses.every(validPose)) throw const FormatException('Invalid pose name');
  Data folders(Data d) => d['folders'] as Data? ?? {};
  final b = folders(base), l = folders(local), r = folders(remote);
  return {
    'poses': poses.toList(),
    'folders': {
      for (final name in merge(b.keys.toSet(), l.keys.toSet(), r.keys.toSet()))
        name: merge(
          _ids(b[name]),
          _ids(l[name]),
          _ids(r[name]),
        ).intersection(poses).toList(),
    },
  };
}

Future<void> syncLibrary(
  PoseStorage storage,
  String key,
  bool Function() current,
) async {
  final uid = storage.accountId!;
  final client = Supabase.instance.client;
  final prefs = await SharedPreferences.getInstance();
  final bucket = client.storage.from('click-poses');
  final table = client.from('click_libraries');
  void check() {
    if (!current() || client.auth.currentUser?.id != uid)
      throw StateError('Library changed');
  }

  final base = jsonDecode(prefs.getString('$key.base') ?? '{}') as Data;
  final deleted = (prefs.getStringList('$key.deleted') ?? []).toSet();
  final files = {
    for (final file in await storage.list()) file.uri.pathSegments.last: file,
  };
  final local = {
    'poses': files.keys.toList(),
    'folders': jsonDecode(prefs.getString(key) ?? '{}'),
  };
  for (int attempt = 0; attempt < 3; attempt++) {
    check();
    final row = await table.select().eq('owner_id', uid).maybeSingle();
    if (row == null && base.isNotEmpty) throw StateError('Library unavailable');
    final remote = row?['data'] as Data? ?? {};
    if (row != null && (remote['poses'] is! List || remote['folders'] is! Map))
      throw const FormatException();
    // Commit deletions before replacement uploads so a full library can free slots.
    final removed = _ids(remote['poses']).intersection(deleted);
    if (removed.isNotEmpty && row != null) {
      final trimmed = mergeLibrary(remote, remote, remote, deleted);
      final result = await table
          .update({'revision': row['revision'] + 1, 'data': trimmed})
          .eq('owner_id', uid)
          .eq('revision', row['revision'])
          .select();
      if (result.isEmpty) continue;
      check();
      continue;
    }
    if (deleted.isNotEmpty) {
      check();
      await bucket.remove([
        for (final id in deleted.where(validPose)) '$uid/$id',
      ]);
    }
    final next = mergeLibrary(base, local, remote, deleted);
    final ids = _ids(next['poses']);
    if (ids.length > accountPoseLimit) throw const PoseLimitReached();
    final existing = _ids(remote['poses']);
    for (final id in ids.difference(existing)) {
      check();
      final copy = await cloudCopy(files[id]!);
      check();
      await bucket.uploadBinary(
        '$uid/$id',
        copy,
        fileOptions: const FileOptions(upsert: true, contentType: "image/jpeg"),
      );
    }
    final pending = <String, String>{};
    for (final id in ids.difference(files.keys.toSet())) {
      check();
      final bytes = await bucket.download('$uid/$id');
      check();
      pending[id] = await storage.stage(id, bytes);
    }
    check();
    if (jsonEncode(remote) != jsonEncode(next)) {
      final values = {
        'owner_id': uid,
        'revision': (row?['revision'] as int? ?? 0) + 1,
        'data': next,
      };
      if (row == null) {
        try {
          await table.insert(values);
        } on PostgrestException catch (e) {
          if (e.code == '23505') continue;
          rethrow;
        }
      } else if ((await table
              .update(values)
              .eq('owner_id', uid)
              .eq('revision', row['revision'])
              .select())
          .isEmpty) {
        continue;
      }
    }
    check();
    for (final entry in pending.entries) {
      storage.finish(entry.key, entry.value);
    }
    for (final id in files.keys.where((id) => !ids.contains(id))) {
      if (_ids(base['poses']).contains(id) || deleted.contains(id))
        files[id]!.deleteSync();
    }
    if (!await prefs.setString(key, jsonEncode(next['folders'])))
      throw StateError('Collection write failed');
    if (!await prefs.setString('$key.base', jsonEncode(next)))
      throw StateError('Baseline write failed');
    check();
    if (deleted.isNotEmpty) {
      await prefs.remove('$key.deleted');
    }
    return;
  }
  throw StateError('Library busy');
}
