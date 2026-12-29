import 'package:click/providers/settings_provider.dart';
import 'package:click/screens/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'Fresh defaults and independent switches persist across reloads',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      List<bool> values(SettingsProvider s) => [
        s.savePhotosToLibrary,
        s.saveLinkPosesToLibrary,
        s.keepPoseAfterPhoto,
      ];
      final settings = SettingsProvider();
      final expected = [true, false, true];
      expect(values(settings), expected);
      await settings.load();
      await t.pumpWidget(
        ChangeNotifierProvider.value(
          value: settings,
          child: const MaterialApp(home: SettingsScreen()),
        ),
      );
      await t.pumpAndSettle();
      final tiles = find.byType(SwitchListTile);
      for (final i in [0, 1, 2, 0, 1, 2]) {
        await t.ensureVisible(tiles.at(i));
        await t.pumpAndSettle();
        expect(t.widget<SwitchListTile>(tiles.at(i)).value, expected[i]);
        await t.tap(tiles.at(i));
        await t.pumpAndSettle();
        expected[i] = !expected[i];
        expect(values(settings), expected);
        final next = SettingsProvider();
        await next.load();
        expect(values(next), expected);
      }
    },
  );
}
