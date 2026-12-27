import 'dart:ui';

import 'package:click/services/focus_mapping.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const preview = Size(300, 400); // Portrait 3:4 camera preview

  test('4:3 frame: tap maps straight through', () {
    final p = framePointToCameraPoint(
      tap: const Offset(150, 100),
      frame: const Size(300, 400),
      preview: preview,
    );
    expect(p.dx, closeTo(0.5, 0.001));
    expect(p.dy, closeTo(0.25, 0.001));
  });

  test('1:1 frame: top edge is not the top of the camera image', () {
    final p = framePointToCameraPoint(
      tap: const Offset(200, 0),
      frame: const Size(400, 400),
      preview: preview,
    );
    expect(p.dx, closeTo(0.5, 0.001));
    expect(p.dy, closeTo(0.125, 0.001)); // Top 12.5% is cropped off
  });

  test('16:9 frame: left edge is not the left of the camera image', () {
    final p = framePointToCameraPoint(
      tap: Offset(0, 400 * 16 / 9 / 2),
      frame: Size(400, 400 * 16 / 9),
      preview: preview,
    );
    expect(p.dx, closeTo(0.125, 0.001)); // Left 12.5% is cropped off
    expect(p.dy, closeTo(0.5, 0.001));
  });
}
