import 'package:click/widgets/shutter_blink.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shutter briefly blacks out, fades and replays on capture', (
    tester,
  ) async {
    double opacity() => tester.widget<Opacity>(find.byType(Opacity)).opacity;
    await tester.pumpWidget(const ShutterBlink(key: ValueKey(1)));
    await tester.pump(const Duration(milliseconds: 30));
    expect(opacity(), 1);
    await tester.pump(const Duration(milliseconds: 50));
    expect(opacity(), inExclusiveRange(0, 1));
    await tester.pump(const Duration(milliseconds: 50));
    expect(opacity(), 0);
    await tester.pumpWidget(const ShutterBlink(key: ValueKey(2)));
    expect(opacity(), 1);
  });
}
