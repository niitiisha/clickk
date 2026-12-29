import 'package:click/screens/email_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Email code, retry, resend and successful verification', (
    tester,
  ) async {
    final sent = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => EmailPage(
                    send: (email) async {
                      sent.add(email);
                    },
                    verify: (email, code) async =>
                        email == sent.last && code == '12345678',
                  ),
                ),
              ),
              child: const Text('Start'),
            ),
          ),
        ),
      ),
    );
    Future<void> tap(String text) async {
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    final field = find.byType(TextField);
    await tap('Start');
    expect(find.textContaining('password'), findsNothing);
    await tap('Send code');
    expect(sent, isEmpty);
    await tester.enterText(field, 'first@example.com');
    await tap('Send code');
    expect(find.textContaining('Resend in'), findsOneWidget);
    await tap('Use a different email');
    await tester.enterText(field, 'second@example.com');
    await tap('Send code');
    await tester.enterText(field, '123456');
    await tap('Verify code');
    expect(find.textContaining('Check the code'), findsOneWidget);
    await tester.pump(const Duration(seconds: 61));
    await tap('Resend code');
    expect(sent, [
      'first@example.com',
      'second@example.com',
      'second@example.com',
    ]);
    await tester.enterText(field, '12345678');
    await tap('Verify code');
    expect(find.text('Start'), findsOneWidget);
  });
}
