import 'package:click/screens/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('All 24 portrait badges render in four columns', (tester) async {
    expect(portraitOptions.length, 24);
    for (final size in [48.0, 90.0]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: size * 4,
                child: Wrap(
                  children: [
                    for (final id in portraitOptions.keys)
                      ClickProfileAvatar(
                        avatar: id,
                        name: 'Click',
                        size: size,
                        selected: id == 'f0',
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Image), findsNWidgets(24));
      expect(tester.takeException(), isNull);
    }
  });
}
