import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:click/providers/settings_provider.dart';
import 'package:click/screens/settings_screen.dart'
    show ClickProfileAvatar, portraitOptions;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:click/screens/welcome_screen.dart';

import 'package:click/screens/guest_setup.dart';

void main() {
  test('Guest and account setup both count as returning launches', () async {
    for (final key in [
      '',
      'guest_setup_complete_v1',
      'account.user.guest_setup_complete_v1',
    ]) {
      SharedPreferences.setMockInitialValues({if (key.isNotEmpty) key: true});
      expect(
        hasCompletedSetup(await SharedPreferences.getInstance()),
        key.isNotEmpty,
      );
    }
  });
  testWidgets('Poster has no login controls and can be skipped mid-animation', (
    t,
  ) async {
    var open = false;
    await t.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, update) => open
              ? const Text('Camera')
              : LaunchPoster(onOpen: () => update(() => open = true)),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 150));
    expect(find.byType(FilledButton), findsNothing);
    expect(find.text('Continue as a guest'), findsNothing);
    await t.tapAt(const Offset(12, 12));
    await t.pumpAndSettle();
    expect(find.text('Camera'), findsOneWidget);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    expect(find.byType(LaunchPoster), findsNothing);
  });
  testWidgets(
    'Account setup prefills editable name, remembers completion and isolates profiles',
    (t) async {
      SharedPreferences.setMockInitialValues({
        'name': 'Guest',
        'guest_setup_complete_v1': true,
      });
      final profile = SettingsProvider(accountId: 'first');
      await profile.load();
      bool complete = false;
      await t.pumpWidget(
        ChangeNotifierProvider.value(
          value: profile,
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () async {
                    complete = await startProfileSetup(
                      context,
                      suggestedName: 'Google Name',
                    );
                  },
                  child: const Text('Start'),
                ),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('Start'));
      await t.pumpAndSettle();
      expect(find.text('Google Name'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'Nora Smith');
      await t.pump();
      await t.tap(find.text('Continue'));
      await t.pumpAndSettle();
      await t.tap(find.text('Skip for now'));
      await t.pumpAndSettle();
      expect(complete, isTrue);
      complete = false;
      await t.tap(find.text('Start'));
      await t.pumpAndSettle();
      expect(complete, isTrue);
      final restored = SettingsProvider(accountId: 'first');
      final other = SettingsProvider(accountId: 'second');
      final guest = SettingsProvider();
      for (final p in [restored, other, guest]) {
        await p.load();
      }
      expect(restored.name, 'Nora Smith');
      expect(restored.avatar, 'initials');
      expect(other.name, isEmpty);
      expect(guest.name, 'Guest');
      expect(guest.avatar, 'initials');
      await t.pumpWidget(
        MaterialApp(
          home: ClickProfileAvatar(
            avatar: restored.avatar,
            name: restored.name,
            size: 64,
          ),
        ),
      );
      expect(find.text('N'), findsOneWidget);
    },
  );

  for (final size in [const Size(320, 568), const Size(430, 932)]) {
    testWidgets('Welcome bounces down and actions work at $size', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = size;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});
      final profile = SettingsProvider();
      await profile.load();
      final taps = <String>[];
      await t.pumpWidget(
        ChangeNotifierProvider.value(
          value: profile,
          child: MaterialApp(
            home: WelcomeIntro(
              onGoogle: () => taps.add('google'),
              onEmail: () => taps.add('email'),
              onGuest: () => taps.add('guest'),
            ),
          ),
        ),
      );
      final title = find.byKey(const ValueKey('click-logo'));
      final y = t.getCenter(title).dy;
      await t.pumpAndSettle();
      expect(t.getCenter(title).dy, greaterThan(y));
      for (final label in [
        'Continue with Google',
        'Continue with email',
        'Continue as a guest',
      ]) {
        await t.tap(find.text(label));
        await t.pumpAndSettle();
      }
      expect(find.text('What should we call you?'), findsOneWidget);
      t.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(t.view.resetViewInsets);
      await t.pumpAndSettle();
      expect(
        t.getBottomLeft(find.byType(TextField)).dy,
        lessThan(size.height - 300),
      );
      await t.enterText(find.byType(TextField), ' Nova ');
      t.view.resetViewInsets();
      await t.pumpAndSettle();
      await t.pump();
      await t.tap(find.text('Continue'));
      await t.pumpAndSettle();
      expect(find.text('Hi, Nova!'), findsOneWidget);
      if (size.width > 350) {
        await t.tap(find.byType(ClickProfileAvatar).first);
        await t.pumpAndSettle();
        await t.tap(find.text('Save avatar'));
      } else {
        await t.tap(find.text('Skip for now'));
      }
      await t.pumpAndSettle();
      final restored = SettingsProvider();
      await restored.load();
      expect(restored.name, 'Nova');
      expect(
        restored.avatar,
        size.width > 350 ? portraitOptions.keys.first : 'initials',
      );
      expect(taps, ['google', 'email', 'guest']);
      expect(t.takeException(), isNull);
    });
  }
}
