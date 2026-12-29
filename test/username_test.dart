import 'package:click/providers/username.dart';
import 'package:click/providers/settings_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('handles normalize and enforce length and alphabet', () {
    expect(normalizeUsername('@N_K'), 'n_k');
    expect(normalizeUsername('a' * 20), 'a' * 20);
    for (final input in [
      '',
      'ab',
      'a' * 21,
      'abc.xyz',
      'a b',
      ' abc',
      'abc ',
      '@@nick',
    ]) {
      expect(() => normalizeUsername(input), throwsFormatException);
    }
  });
  test(
    'account receives a starter handle and conflicts preserve previous handle',
    () async {
      SharedPreferences.setMockInitialValues({});
      final account = SettingsProvider(
        accountId: 'a',
        usernameRequest: (value) async {
          if (value == 'taken') throw const FormatException('Taken');
          return value ?? 'click_abcd1234';
        },
      );
      await account.load();
      expect(account.username, 'click_abcd1234');
      await account.setUsername('My_Name');
      await expectLater(account.setUsername('TAKEN'), throwsFormatException);
      expect(account.username, 'my_name');
      await expectLater(
        SettingsProvider().setUsername('new'),
        throwsStateError,
      );
    },
  );
}
