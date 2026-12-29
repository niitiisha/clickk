import 'package:click/providers/settings_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('Profile details persist and can be cleared', () async {
    SharedPreferences.setMockInitialValues({});
    final first = SettingsProvider();
    await first.saveDetails(
      mobile: ' +1 555 0100 ',
      email: 'test@example.com',
      birthDate: DateTime(2000, 2, 29),
      gender: 'Woman',
    );
    final second = SettingsProvider();
    await second.load();
    expect(second.mobile, '+1 555 0100');
    expect(second.email, 'test@example.com');
    expect(second.birthDate, DateTime(2000, 2, 29));
    expect(second.gender, 'Woman');
    await second.saveDetails(
      mobile: '',
      email: '',
      birthDate: null,
      gender: '',
    );
    final third = SettingsProvider();
    await third.load();
    expect(third.birthDate, isNull);
    expect([third.mobile, third.email, third.gender], ['', '', '']);
  });
}
