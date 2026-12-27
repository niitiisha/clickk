import 'package:camera/camera.dart';
import 'package:click/main.dart';
import 'package:click/lenses.dart';
import 'package:click/viewfinder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Lens camera(String id, CameraLensType type, {bool front = false}) => Lens(
  name: id,
  lensType: type,
  lensDirection: front ? CameraLensDirection.front : CameraLensDirection.back,
  sensorOrientation: 90,
);

void main() {
  final wide = camera('primary', CameraLensType.wide);
  final front = camera('selfie', CameraLensType.wide, front: true);
  final tele = camera('zoom', CameraLensType.telephoto);
  test('prefer a reported rear wide camera with a selfie fallback', () {
    expect(preferred([front, tele, wide]), wide);
    expect(preferred([front]), front);
    expect(preferred([]), isNull);
  });
  test('unclassified cameras remain individually selectable', () {
    final group = [
      camera('1', CameraLensType.unknown),
      camera('2', CameraLensType.unknown),
    ];
    expect(group.map((c) => lensLabel(c, group)), ['Lens 1', 'Lens 2']);
  });
  testWidgets('no camera offers a working retry', (t) async {
    var calls = 0;
    await t.pumpWidget(
      Click(
        discover: () async {
          calls++;
          return [];
        },
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('No camera detected'), findsOneWidget);
    await t.tap(find.text('Retry'));
    await t.pumpAndSettle();
    expect(calls, 2);
  });
  testWidgets('permission errors explain recovery', (t) async {
    await t.pumpWidget(
      Click(
        discover: () async =>
            throw CameraException('CameraAccessDenied', 'Denied'),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Allow camera access in Settings'), findsOneWidget);
  });
  for (final (width, height, top, bottom, platform) in [
    (320, 568, 20, 0, TargetPlatform.iOS),
    (375, 667, 20, 0, TargetPlatform.iOS),
    (393, 852, 59, 34, TargetPlatform.iOS),
    (430, 932, 59, 34, TargetPlatform.iOS),
    (360, 740, 24, 48, TargetPlatform.android),
  ]) {
    testWidgets('$platform $width x $height safe shutter and reported lenses', (
      t,
    ) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(width.toDouble(), height.toDouble());
      addTearDown(t.view.reset);
      Lens? switched;
      int shots = 0;
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: platform),
          home: MediaQuery(
            data: MediaQueryData(
              size: t.view.physicalSize,
              padding: EdgeInsets.only(
                top: top.toDouble(),
                bottom: bottom.toDouble(),
              ),
            ),
            child: Viewfinder(
              preview: const ColoredBox(color: Colors.black),
              ratio: .75,
              error: null,
              retry: () {},
              pose: null,
              shot: null,
              pick: () {},
              remove: () {},
              lenses: [wide, tele],
              selected: wide,
              change: (lens) => switched = lens,
              flip: null,
              shutter: () => shots++,
            ),
          ),
        ),
      );
      expect(t.takeException(), isNull);
      final button = find.byTooltip('Take photo');
      expect(t.getRect(button).bottom, lessThanOrEqualTo(height - bottom));
      expect(t.getRect(button).center.dx, closeTo(width / 2, 1));
      expect(find.text('Ultra'), findsNothing);
      await t.tap(find.text('Tele'));
      expect(switched, tele);
      await t.tap(button);
      expect(shots, 1);
    });
  }
}
