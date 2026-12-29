import 'package:click/providers/settings_provider.dart';
import 'package:click/providers/account_details.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeStore implements ProfileStore {
  ProfileFields? row;
  bool fail = false;
  @override
  Future<ProfileFields?> read() async => row;
  @override
  Future<void> save(ProfileFields fields, {bool initial = false}) async {
    if (fail) throw StateError('offline');
    if (initial && row != null) return;
    row = {...?row, ...fields};
  }
}

void main() {
  test(
    'restores account details, preserves unrelated edits and clears fields',
    () async {
      SharedPreferences.setMockInitialValues({
        'account.a.profile_details_v1': ['123', '', '2000-02-29', 'Woman'],
        'account.a.profile_avatar': 'icon1',
      });
      final store = FakeStore();
      SettingsProvider phone() =>
          SettingsProvider(accountId: 'a', store: store);
      final first = phone();
      await first.load();
      expect(store.row, {
        'mobile': '123',
        'gender': 'Woman',
        'avatar': 'icon1',
        'date_of_birth': '2000-02-29',
      });
      await first.setAvatar('icon2');
      await first.saveDetails(
        mobile: '456',
        email: 'ignored',
        birthDate: null,
        gender: '',
      );
      SharedPreferences.setMockInitialValues({});
      final second = phone();
      await second.load();
      expect(second.mobile, '456');
      expect(second.avatar, 'icon2');
      expect(second.birthDate, isNull);
      expect(second.gender, '');
      expect(store.row!.containsKey('email'), false);
      await second.setAvatar('initials');
      await first.saveDetails(
        mobile: '789',
        email: '',
        birthDate: null,
        gender: '',
      );
      expect(store.row!['avatar'], 'initials');
      store.fail = true;
      await expectLater(second.setAvatar('icon3'), throwsStateError);
      expect(second.avatar, 'initials');
    },
  );
  test('guest changes stay local', () async {
    SharedPreferences.setMockInitialValues({});
    final store = FakeStore();
    final guest = SettingsProvider(store: store);
    await guest.setAvatar('icon1');
    await guest.saveDetails(
      mobile: '123',
      email: '',
      birthDate: null,
      gender: '',
    );
    expect(store.row, isNull);
  });
}
