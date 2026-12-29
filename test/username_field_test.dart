import 'dart:async';

import 'package:click/widgets/username_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('debounces typing, strips @ and ignores outdated results', (
    t,
  ) async {
    final requests = <String, Completer<bool>>{};
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: UsernameField(
            controller: controller,
            decoration: const InputDecoration(labelText: 'Username'),
            enabled: true,
            onEdit: () {},
            check: (name) => (requests[name] = Completer<bool>()).future,
          ),
        ),
      ),
    );
    final field = find.byType(TextField);
    Future<void> type(String value) async {
      await t.enterText(field, value);
      await t.pump(const Duration(milliseconds: 360));
    }

    for (final input in [' abc', 'abc ', 'ab c']) {
      await t.enterText(field, input);
      await t.pump();
      expect(
        find.text('Only letters, numbers and underscores are allowed.'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.close_rounded), findsOneWidget);
      await t.pump(const Duration(milliseconds: 360));
      expect(requests, isEmpty);
    }
    await t.enterText(field, 'abc');
    await type('@First');
    expect(controller.text, 'first');
    expect(requests.keys, ['first']);
    await type('second');
    requests['second']!.complete(true);
    await t.pumpAndSettle();
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    requests['first']!.complete(false);
    await t.pumpAndSettle();
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    await type('third');
    requests['third']!.complete(false);
    await t.pumpAndSettle();
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);
    await type('offline');
    requests['offline']!.completeError(StateError('offline'));
    await t.pumpAndSettle();
    expect(find.byIcon(Icons.close_rounded), findsNothing);
    expect(find.textContaining('Couldn’t check'), findsOneWidget);
  });
}
