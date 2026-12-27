import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

// Enter Click's numeric Apple ID from App Store Connect before release.
// This is the app's ID, not your Apple Account or bundle ID.
const _appStoreId = '';//remind me to add the app store id before release

// This checks the India storefront. Change it if you launch elsewhere.
const _storeCountry = 'in';

class AppUpdateCard extends StatefulWidget {
  const AppUpdateCard({super.key});

  @override
  State<AppUpdateCard> createState() => _AppUpdateCardState();
}

class _AppUpdateCardState extends State<AppUpdateCard> {
  // Check once per widget instance, not on every Profile rebuild.
  late final Future<String?> _availableVersion = _checkForUpdate();

  Future<String?> _checkForUpdate() async {
    if (kIsWeb ||
        defaultTargetPlatform != TargetPlatform.iOS ||
        !RegExp(r'^\d+$').hasMatch(_appStoreId)) {
      return null;
    }

    try {
      final installed = await PackageInfo.fromPlatform();
      final lookup = Uri.https('itunes.apple.com', '/lookup', {
        'id': _appStoreId,
        'country': _storeCountry,
        'entity': 'software',
      });

      final response = await http
          .get(lookup)
          .timeout(const Duration(seconds: 5));
      if (response.statusCode != 200) return null;

      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is! Map<String, dynamic>) return null;

      final results = data['results'];
      if (results is! List) return null;

      for (final item in results) {
        if (item is! Map<String, dynamic> ||
            item['trackId'].toString() != _appStoreId) {
          continue;
        }

        final storeVersion = item['version'];
        if (storeVersion is String &&
            _isNewer(storeVersion, installed.version)) {
          return storeVersion;
        }
      }
    } catch (error) {
      // Being offline should never stop the Profile page from opening.
      debugPrint('Click update check failed: $error');
    }

    return null;
  }

  bool _isNewer(String storeVersion, String installedVersion) {
    final format = RegExp(r'^\d+(\.\d+){0,2}$');
    if (!format.hasMatch(storeVersion) || !format.hasMatch(installedVersion)) {
      return false;
    }

    final store = storeVersion.split('.').map(int.parse).toList();
    final installed = installedVersion.split('.').map(int.parse).toList();

    // Compare each number so 1.10.0 is newer than 1.9.0.
    for (var i = 0; i < 3; i++) {
      final a = i < store.length ? store[i] : 0;
      final b = i < installed.length ? installed[i] : 0;
      if (a != b) return a > b;
    }

    return false;
  }

  Future<void> _openAppStore() async {
    final page = Uri.https(
      'apps.apple.com',
      '/$_storeCountry/app/id$_appStoreId',
    );

    try {
      if (await launchUrl(
        page.replace(scheme: 'itms-apps'),
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } catch (error) {
      debugPrint('Could not open the App Store app: $error');
    }

    // Fall back to the public listing if the native app cannot open.
    try {
      if (await launchUrl(page, mode: LaunchMode.externalApplication)) {
        return;
      }
    } catch (error) {
      debugPrint('Could not open the App Store listing: $error');
    }

    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(content: Text('Could not open the App Store.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: _availableVersion,
      builder: (context, snapshot) {
        final version = snapshot.data;
        if (version == null) return const SizedBox.shrink();

        return Padding(
          // No extra gap when the card is hidden.
          padding: const EdgeInsets.only(bottom: 20),
          child: Material(
            color: const Color(0xFF202026),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(26),
              side: const BorderSide(color: Color(0xFF303038)),
            ),
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 4,
              ),
              leading: const Icon(
                CupertinoIcons.arrow_clockwise,
                color: Color(0xFFB5B5BF),
              ),
              title: const Text(
                'App update available',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF3B242A),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'v$version',
                      style: const TextStyle(
                        color: Color(0xFFFF7B88),
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    CupertinoIcons.chevron_right,
                    color: Color(0xFFB5B5BF),
                    size: 16,
                  ),
                ],
              ),
              onTap: _openAppStore,
            ),
          ),
        );
      },
    );
  }
}
