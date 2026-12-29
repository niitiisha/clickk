import 'dart:io';
import 'dart:typed_data';
import 'dart:math';

import 'package:click/providers/saved_poses_provider.dart';
import 'package:click/services/pose_upload.dart';
import 'package:click/screens/account_password.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image/image.dart' as img;

void main() {
  test('signed-in local and link imports share 20 slots', () async {
    SharedPreferences.setMockInitialValues({});
    final dir = await Directory.systemTemp.createTemp();
    addTearDown(() => dir.delete(recursive: true));
    final file = await File('${dir.path}/sample.jpg').writeAsBytes([1, 2]);
    final saved = SavedPosesProvider(accountId: 'test', documents: dir);
    addTearDown(saved.dispose);
    expect(await saved.importPaths(List.filled(21, file.path)), 20);
    expect(await saved.importPaths([file.path]), 0);
    await expectLater(
      saved.addFromLink('https://example.com/test.jpg'),
      throwsA(isA<PoseLimitReached>()),
    );
    expect(saved.poses.length, 20);
    await saved.delete(saved.poses.first);
    expect(await saved.importPaths([file.path]), 1);
  });
  test('cloud copy is a bounded JPEG', () async {
    final random = Random(1);
    final bytes = Uint8List.fromList(
      List.generate(900 * 900 * 4, (_) => random.nextInt(256)),
    );
    final copy = await encodeCloudImage(bytes, 900, 900);
    expect(copy.length, lessThanOrEqualTo(400000));
    expect(img.decodeJpg(copy), isNotNull);
  });
  test('password confirmation and length', () {
    expect(newPasswordError('short', 'short'), isNotNull);
    expect(newPasswordError('x' * 15, 'y' * 15), isNotNull);
    expect(newPasswordError('x' * 15, 'x' * 15), isNull);
  });
}
