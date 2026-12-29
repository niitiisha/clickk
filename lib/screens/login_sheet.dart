import 'email_page.dart';

import 'package:flutter/material.dart';

import '../services/google_login.dart';

import 'package:provider/provider.dart';

import '../providers/clicks_provider.dart';
import '../services/click_session.dart';
import '../services/photo_storage.dart';

Future<bool> confirmGalleryReset(
  BuildContext context, {
  bool logout = false,
}) async {
  ClickSession.cancel();
  final clicks = context.read<ClicksProvider>();
  final files = await clicks.snapshot();
  if (!context.mounted) return false;
  final count = files.where((f) => !PhotoStorage.wasSaved(f)).length;
  if (count > 0) {
    final action = logout ? 'Log out' : 'Sign in';
    final approved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Unsaved photos'),
        content: Text(
          'Click can’t confirm that $count ${count == 1 ? "photo was" : "photos were"} saved to Photos. ${logout ? "Logging out" : "Signing in"} clears Your clicks. Cancel to save them first.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              '$action and discard',
              style: const TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );
    if (approved != true || !context.mounted) return false;
  }
  ClickSession.approve(clicks.accountId, files);
  return true;
}

Future<void> showLoginOptions(
  BuildContext context, {
  bool forLink = false,
  String? reason,
}) async {
  final choice = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: const Color(0xff1d1f21),
    useSafeArea: true,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              reason ?? (forLink ? 'Sign in to add a link' : 'Log in to Click'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            if (forLink)
              const Text(
                'Importing linked poses is free with a Click account. After sign-in, reopen Add with a link.',
                textAlign: TextAlign.center,
              ),
            const Text(
              'Signing in clears Your clicks. Guest poses stay on this device and return when you log out.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 22),
            for (final google in [true, false])
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 52),
                    foregroundColor: Colors.black,
                    backgroundColor: google
                        ? Colors.white
                        : const Color(0xff00a5eb),
                  ),
                  onPressed: () =>
                      Navigator.pop(sheet, google ? 'google' : 'email'),
                  child: Text(
                    google ? 'Continue with Google' : 'Continue with email',
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
  if (!context.mounted || choice == null) return;
  if (!await confirmGalleryReset(context) || !context.mounted) return;
  if (choice == 'email') {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const EmailPage()),
    );
  } else {
    await signInToClick();
  }
}
