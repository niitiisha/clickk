import 'dart:io';
import 'dart:convert';

import 'package:click/services/photo_storage.dart';
import 'package:click/services/pose_storage.dart';
import 'package:click/providers/settings_provider.dart';
import 'package:click/providers/saved_poses_provider.dart';
import 'package:click/screens/edit_profile_screen.dart';
import 'package:click/screens/saved_poses_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Directory root;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    root = Directory.systemTemp.createTempSync('click_library_');
  });
  tearDown(() => root.deleteSync(recursive: true));
  test(
    'Guest and account libraries cannot list or delete each other’s files',
    () async {
      final source = File('${root.path}/test.jpg')..writeAsStringSync('sample');
      final keys = <String>{};
      for (final owner in [null, 'one', 'two']) {
        final photos = PhotoStorage(accountId: owner, documents: root);
        final poses = PoseStorage(accountId: owner, documents: root);
        keys.add(SavedPosesProvider(accountId: owner).collectionKey);
        expect(await photos.list(), isEmpty);
        expect(await poses.list(), isEmpty);
        final shot = await photos.keepInApp(source);
        final pose = await poses.importFile(source.path);
        if (owner != null) {
          await expectLater(
            PhotoStorage(documents: root).delete(shot),
            throwsArgumentError,
          );
          await expectLater(
            PoseStorage(documents: root).delete(pose),
            throwsArgumentError,
          );
        }
      }
      expect(keys.length, 3);
      expect((await PhotoStorage(documents: root).list()).length, 1);
      expect((await PoseStorage(documents: root).list()).length, 1);
    },
  );
  test('Signed-in importer accepts shared text, redirects, HTML metadata and direct images', () async {
    final storage = PoseStorage(accountId: 'one', documents: root);
    final bytes = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
    );
    final client = MockClient((req) async {
      if (req.url.path == '/short')
        return http.Response(
          '',
          302,
          headers: {'location': 'https://example.org/page/123'},
        );
      if (req.url.path == '/page/123')
        return http.Response(
          '<meta content="pic.png?a=1&amp;b=2" property="og:image">',
          200,
        );
      if (req.url.path == '/blocked') return http.Response('Restricted', 403);
      expect(req.url.toString(), 'https://example.org/page/pic.png?a=1&b=2');
      return http.Response.bytes(bytes, 200);
    });
    for (final url in [
      'Take a look! https://example.org/short',
      'https://example.org/page/pic.png?a=1&b=2',
    ]) {
      final file = await storage.saveFromLink(url, client: client);
      expect(file.readAsBytesSync(), bytes);
    }
    await expectLater(
      storage.saveFromLink('https://example.org/blocked', client: client),
      throwsA(isA<PoseLinkException>()),
    );
    await expectLater(
      PoseStorage(documents: root)
          .saveFromLink('https://example.org/short', client: client),
      throwsA(isA<PoseLinkException>()),
    );
  });
  testWidgets(
    'Authenticated email overrides local profile text and is locked',
    (t) async {
      final profile = SettingsProvider(
        accountId: 'one',
        authEmail: 'verified@example.com',
      );
      await profile.saveDetails(
        mobile: '',
        email: 'other@example.com',
        birthDate: null,
        gender: '',
      );
      await t.pumpWidget(
        ChangeNotifierProvider.value(
          value: profile,
          child: const MaterialApp(home: EditProfileScreen()),
        ),
      );
      await t.pumpAndSettle();
      expect(
        t
            .widgetList<TextField>(find.byType(TextField))
            .singleWhere((f) => f.controller?.text == 'verified@example.com')
            .readOnly,
        isTrue,
      );
    },
  );
  testWidgets('Guest link import opens login choices', (t) async {
    await t.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => SavedPosesProvider(),
        child: const MaterialApp(home: SavedPosesScreen()),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Add with a link'));
    await t.pumpAndSettle();
    expect(find.text('Sign in to add a link'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('Continue with email'), findsOneWidget);
  });
}
