import 'dart:io';

import 'package:click/providers/saved_poses_provider.dart';
import 'package:click/services/click_session.dart';
import 'package:click/services/photo_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Directory root;
  late File source;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    ClickSession.cancel();
    root = await Directory.systemTemp.createTemp();
    source = await File('${root.path}/test.jpg').writeAsBytes([1, 2]);
  });
  tearDown(() async {
    await root.delete(recursive: true);
  });
  test('guest batch and overlapping imports share six slots', () async {
    final guest = SavedPosesProvider(documents: root);
    expect(guest.canCreateCollections, false);
    expect(
      await Future.wait([
        guest.importPaths(List.filled(5, source.path)),
        guest.importPaths(List.filled(3, source.path)),
      ]),
      [5, 1],
    );
    expect(await guest.importPaths([source.path]), 0);
    await guest.delete(guest.poses.first);
    expect(await guest.importPaths([source.path]), 1);
    expect(guest.poses, hasLength(6));
    expect(SavedPosesProvider(accountId: 'abc').canCreateCollections, true);
  });
  test(
    'session persists until account switch and never restores old shots',
    () async {
      Future<PhotoStorage> open(String? id) =>
          ClickSession.open(id, documents: root);
      final guest = await open(null);
      final shot = await guest.keepInApp(source);
      expect(PhotoStorage.wasSaved(shot), false);
      await PhotoStorage.markSaved(shot);
      expect(PhotoStorage.wasSaved(shot), true);
      ClickSession.approve(null, [shot]);
      expect(await (await open(null)).list(), hasLength(1));
      ClickSession.cancel();
      expect(await shot.exists(), true);
      ClickSession.approve(null, [shot]);
      final user = await open('abc');
      expect(await user.list(), isEmpty);
      expect(await shot.exists(), false);
      final other = await user.keepInApp(source);
      ClickSession.approve('abc', [other]);
      expect(await (await open(null)).list(), isEmpty);
      expect(await other.exists(), false);
      expect(await (await open('abc')).list(), isEmpty);
      expect(await source.exists(), true);
    },
  );
}
