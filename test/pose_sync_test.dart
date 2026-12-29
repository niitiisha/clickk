import 'package:flutter_test/flutter_test.dart';
import 'package:click/services/pose_sync.dart';

void main() {
  const a = 'pose_1_1.jpg', b = 'pose_2_1.jpg';
  Data library(List<String> ids) => {
    'poses': ids,
    'folders': {'Travel': ids},
  };
  test('second phone restores photos and memberships', () {
    expect(mergeLibrary({}, {}, library([a]), {}), library([a]));
  });
  test('offline additions merge with another phone', () {
    final merged = mergeLibrary({}, library([a]), library([b]), {});
    expect(merged['folders']['Travel'], unorderedEquals([a, b]));
  });
  test('explicit deletion removes membership but missing file restores', () {
    final base = library([a]);
    expect(mergeLibrary(base, {}, base, {})['poses'], [a]);
    expect(mergeLibrary(base, base, base, {a}), library([]));
    expect(mergeLibrary(base, base, library([]), {}), library([]));
  });
  test('unsafe names rejected', () {
    expect(
      () => mergeLibrary({}, {}, library(['../photo.jpg']), {}),
      throwsFormatException,
    );
  });
}
