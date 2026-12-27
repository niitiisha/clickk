import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsProvider extends ChangeNotifier {
  // Existing keys are unchanged, so saved preferences are preserved.
  static const _kName = 'name';
  static const _kSavePhotos = 'save_photos_to_library';
  static const _kSaveLinkPoses = 'save_link_poses_to_library';
  static const _kKeepPose = 'keep_pose_after_photo';
  static const _kAvatar = 'profile_avatar'; // NEW: AVATAR

  late SharedPreferences _prefs;
  Future<void>? _loadFuture;

  String _name = '';
  String _avatar = 'camera'; // NEW: AVATAR
  bool _savePhotosToLibrary = true;
  bool _saveLinkPosesToLibrary = true;
  bool _keepPoseAfterPhoto = true;

  String get name => _name;
  String get avatar => _avatar;
  bool get savePhotosToLibrary => _savePhotosToLibrary;
  bool get saveLinkPosesToLibrary => _saveLinkPosesToLibrary;
  bool get keepPoseAfterPhoto => _keepPoseAfterPhoto;

  Future<void> load() => _loadFuture ??= _readPreferences();

  Future<void> _readPreferences() async {
    _prefs = await SharedPreferences.getInstance();
    _name = _prefs.getString(_kName) ?? '';
    _avatar = _prefs.getString(_kAvatar) ?? 'camera';
    _savePhotosToLibrary = _prefs.getBool(_kSavePhotos) ?? true;
    _saveLinkPosesToLibrary = _prefs.getBool(_kSaveLinkPoses) ?? true;
    _keepPoseAfterPhoto = _prefs.getBool(_kKeepPose) ?? true;
    notifyListeners();
  }

  Future<void> setName(String value) async {
    await load();
    final name = value.trim();

    // CHANGED: update the UI only after the preference write succeeds.
    if (!await _prefs.setString(_kName, name)) {
      throw StateError('Could not save the profile name.');
    }
    _name = name;
    notifyListeners();
  }

  // NEW: AVATAR: stores the chosen icon or 'initials' locally.
  Future<void> setAvatar(String value) async {
    await load();
    if (!await _prefs.setString(_kAvatar, value)) {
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
