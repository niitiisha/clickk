import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:permission_handler/permission_handler.dart';

/// NEW: SAVED POSES: asks for Photos access the iOS way.
/// First time → iOS shows its own prompt (only once, ever).
/// Already allowed (full or "Limited") → no prompt.
/// Denied earlier → offer Settings instead of asking again.
Future<bool> ensurePhotoAccess(BuildContext context) async {
  // Android's system Photo Picker needs no permission
  if (!Platform.isIOS) return true;

  var status = await Permission.photos.status;
  if (status.isGranted || status.isLimited) return true;

  if (status.isPermanentlyDenied || status.isRestricted) {
    if (context.mounted) await _showSettingsDialog(context);
    return false;
  }

  status = await Permission.photos.request(); // The one-time iOS prompt
  return status.isGranted || status.isLimited;
}

Future<void> _showSettingsDialog(BuildContext context) {
  return showCupertinoDialog<void>(
    context: context,
    builder: (dialogContext) => CupertinoAlertDialog(
      title: const Text('Allow access to Photos'),
      content: const Text(
        'Click needs access to your photos to add poses. '
        'You can turn it on in Settings.',
      ),
      actions: [
        CupertinoDialogAction(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Not now'),
        ),
        CupertinoDialogAction(
          isDefaultAction: true,
          onPressed: () {
            Navigator.pop(dialogContext);
            openAppSettings(); // From permission_handler
          },
          child: const Text('Open Settings'),
        ),
      ],
    ),
  );
}
