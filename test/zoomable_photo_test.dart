import 'package:click/widgets/zoomable_photo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('double tap animates around the finger and returns to fit', (
    t,
  ) async {
    final changes = <bool>[];
    await t.pumpWidget(
      MaterialApp(
        home: ZoomablePhoto(
          onZoomChanged: changes.add,
          child: const ColoredBox(color: Colors.black),
        ),
      ),
    );
    final controller = t
        .widget<InteractiveViewer>(find.byType(InteractiveViewer))
        .transformationController!;
    const point = Offset(142, 171);
    Future<void> doubleTap() async {
      await t.tapAt(point);
      await t.pump(const Duration(milliseconds: 80));
      await t.tapAt(point);
      await t.pump();
      await t.pump(const Duration(milliseconds: 140));
      expect(controller.value.getMaxScaleOnAxis(), inExclusiveRange(1, 2));
      expect(
        (MatrixUtils.transformPoint(controller.value, point) - point).distance,
        lessThan(.01),
      );
      await t.pumpAndSettle();
    }

    await doubleTap();
    expect(controller.value.getMaxScaleOnAxis(), 2);
    await doubleTap();
    expect(controller.value, Matrix4.identity());
    expect(changes, [true, false]);
  });
}
