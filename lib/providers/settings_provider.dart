import 'username.dart';
import 'account_details.dart';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsProvider extends ChangeNotifier {
  SettingsProvider({
    this.accountId,
    this.authEmail,
    this.liveEmail,
    this.readName,
    this.writeName,
    this.usernameRequest,
    this.store,
  });
  final Future<String?> Function()? readName;
  final Future<void> Function(String)? writeName;
  final ProfileStore? store;
  ProfileStore? get _cloud => accountId == null ? null : store;
  static ProfileFields _fields(List<String> values) => {
    'mobile': values[0].isEmpty ? null : values[0],
    'date_of_birth': values[2].isEmpty ? null : values[2],
    'gender': values[3].isEmpty ? null : values[3],
  };
  Future<void> _restore() async {
    final cloud = _cloud;
    if (cloud == null) return;
    var row = await cloud.read().timeout(const Duration(seconds: 5));
    if (row == null) {
      await cloud.save({
        ..._fields(_details),
        'avatar': _avatar,
      }, initial: true);
      row = await cloud.read().timeout(const Duration(seconds: 5));
    }
    if (row == null) return;
    _details = [
      row['mobile'] ?? '',
      '',
      row['date_of_birth'] ?? '',
      row['gender'] ?? '',
    ];
    _avatar = row['avatar'] ?? 'initials';
    await _prefs.setStringList(_key(_detailsKey), _details);
    await _prefs.setString(_key(_kAvatar), _avatar);
  }

  final Future<String> Function(String?)? usernameRequest;
  String _username = '';
  String get username => _username;
  Future<void> setUsername(String raw) async {
    await load();
    if (accountId == null || usernameRequest == null)
      throw StateError('Sign in required');
    final value = normalizeUsername(raw);
    if (value == _username) return;
    _username = await usernameRequest!(value);
    await _prefs.setString(_key('username'), _username);
    notifyListeners();
  }

  Future<void> _loadUsername() async {
    if (accountId == null || usernameRequest == null) return;
    _username = _prefs.getString(_key('username')) ?? '';
    try {
      _username = await usernameRequest!(null)
          .timeout(const Duration(seconds: 5));
      await _prefs.setString(_key('username'), _username);
    } catch (_) {
      debugPrint('Username unavailable. Keeping cached value.');
    }
  }

  bool namePending = false;
  final String? Function()? liveEmail;
  final String? authEmail;
  final String? accountId;
  String _key(String key) =>
      accountId == null ? key : 'account.$accountId.$key';
  String get setupKey => _key('guest_setup_complete_v1');

  // Existing keys are unchanged, so saved preferences are preserved.
  static const _kName = 'name';
  static const _kSavePhotos = 'save_photos_to_library';
  static const _kSaveLinkPoses = 'save_link_poses_to_library';
  static const _kKeepPose = 'keep_pose_after_photo';
  static const _kAvatar = 'profile_avatar'; // NEW: AVATAR

  late SharedPreferences _prefs;
  Future<void>? _loadFuture;

  String _name = '';
  String _avatar = 'initials'; // NEW: AVATAR
  bool _savePhotosToLibrary = true;
  bool _saveLinkPosesToLibrary = false;
  bool _keepPoseAfterPhoto = true;

  static const _detailsKey = 'profile_details_v1';
  List<String> _details = const ['', '', '', ''];
  String get mobile => _details[0];
  String get email =>
      accountId == null ? _details[1] : liveEmail?.call() ?? authEmail ?? '';
  DateTime? get birthDate => DateTime.tryParse(_details[2]);
  String get gender => _details[3];

  Future<void> saveDetails({
    required String mobile,
    required String email,
    required DateTime? birthDate,
    required String gender,
  }) async {
    await load();
    final values = [
      mobile.trim(),
      accountId == null ? email.trim() : '',
      birthDate?.toIso8601String().split('T').first ?? '',
      gender.trim(),
    ];
    final previous = _fields(_details);
    final changes = _fields(values)
      ..removeWhere((key, value) => previous[key] == value);
    if (changes.isNotEmpty) await _cloud?.save(changes);
    if (!await _prefs.setStringList(_key(_detailsKey), values))
      throw StateError('Profile save failed');
    _details = values;
    notifyListeners();
  }

  String get name => _name;
  String get avatar => _avatar;
  bool get savePhotosToLibrary => _savePhotosToLibrary;
  bool get saveLinkPosesToLibrary => _saveLinkPosesToLibrary;
  bool get keepPoseAfterPhoto => _keepPoseAfterPhoto;

  Future<void> load() => _loadFuture ??= _readPreferences();

  Future<void> _readPreferences() async {
    _prefs = await SharedPreferences.getInstance();
    final handleReady = _loadUsername();
    final details = _prefs.getStringList(_key(_detailsKey));
    if (details != null && details.length == 4) _details = details;
    _name = _prefs.getString(_key(_kName)) ?? '';
    if (accountId != null && readName != null && writeName != null) {
      try {
        final remote = await readName!().timeout(const Duration(seconds: 5));
        if (remote != null) {
          _name = remote;
          await _prefs.setString(_key(_kName), remote);
        } else if (_name.isNotEmpty) {
          await writeName!(_name);
        }
      } catch (_) {
        namePending = true;
      }
    }
    _avatar = _prefs.getString(_key(_kAvatar)) ?? 'initials';
    try {
      await _restore();
    } catch (_) {
      debugPrint('Profile sync unavailable. Using the local profile.');
    }
    await handleReady;
    _savePhotosToLibrary = _prefs.getBool(_kSavePhotos) ?? true;
    _saveLinkPosesToLibrary = _prefs.getBool(_kSaveLinkPoses) ?? false;
    _keepPoseAfterPhoto = _prefs.getBool(_kKeepPose) ?? true;
    notifyListeners();
  }

  Future<void> setName(String value) async {
    await load();
    final name = value.trim();

    if (accountId != null && writeName != null) {
      if (name.isEmpty) throw ArgumentError('Enter a name');
      await writeName!(name);
      namePending = false;
    }
    if (!await _prefs.setString(_key(_kName), name)) {
      throw StateError('Could not save the profile name.');
    }
    _name = name;
    notifyListeners();
  }

  Future<void> setAvatar(String value) async {
    await load();
    await _cloud?.save({'avatar': value});
    if (!await _prefs.setString(_key(_kAvatar), value)) {
      throw StateError('Could not save the profile avatar.');
    }
    _avatar = value;
    notifyListeners();
  }

  Future<void> setSavePhotosToLibrary(bool value) =>
      _saveBool(_kSavePhotos, value, () => _savePhotosToLibrary = value);

  Future<void> setSaveLinkPosesToLibrary(bool value) =>
      _saveBool(_kSaveLinkPoses, value, () => _saveLinkPosesToLibrary = value);

  Future<void> setKeepPoseAfterPhoto(bool value) =>
      _saveBool(_kKeepPose, value, () => _keepPoseAfterPhoto = value);

  Future<void> _saveBool(String key, bool value, VoidCallback apply) async {
    await load();
    if (!await _prefs.setBool(key, value)) {
      throw StateError('Could not save the setting.');
    }
    apply();
    notifyListeners();
  }
}
