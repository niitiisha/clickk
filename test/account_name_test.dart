import 'package:click/providers/settings_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
    'migrates existing account name once and uses latest remote value',
    () async {
      SharedPreferences.setMockInitialValues({
        'account.a.name': 'Local',
        'name': 'Guest',
      });
      String? server;
      int writes = 0;
      SettingsProvider profile(String? id) => SettingsProvider(
        accountId: id,
        readName: () async => server,
        writeName: (value) async {
          writes++;
          server = value;
        },
      );
      final a = profile('a');
      await a.load();
      expect(server, 'Local');
      await a.setName(' Updated ');
      expect(server, 'Updated');
      server = 'Other phone';
      final b = profile('a');
      await b.load();
      expect(b.name, 'Other phone');
      await profile(null).setName('Private');
      expect(writes, 2);
      expect(server, 'Other phone');
    },
  );
  test('failed remote edit does not report local success', () async {
    SharedPreferences.setMockInitialValues({});
    final profile = SettingsProvider(
      accountId: 'a',
      readName: () async => 'Before',
      writeName: (_) async => throw StateError('offline'),
    );
    await expectLater(profile.setName('After'), throwsStateError);
    expect(profile.name, 'Before');
  });
}
