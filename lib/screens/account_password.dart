import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

String? newPasswordError(String value, String repeat) {
  if (value.runes.length < 12 || value.trim().isEmpty)
    return 'Use at least 12 characters.';
  if (value != repeat) return 'Passwords do not match.';
  return null;
}

class AccountPassword extends StatefulWidget {
  const AccountPassword({super.key});
  @override
  State<AccountPassword> createState() => _AccountPasswordState();
}

class _AccountPasswordState extends State<AccountPassword> {
  final auth = Supabase.instance.client.auth;
  late final uid = auth.currentUser?.id;
  final code = TextEditingController(),
      password = TextEditingController(),
      repeat = TextEditingController();
  bool busy = false, sent = false;
  String? error;
  @override
  void dispose() {
    code.dispose();
    password.dispose();
    repeat.dispose();
    super.dispose();
  }

  Future<void> submit({bool send = false}) async {
    if (busy || uid == null || auth.currentUser?.id != uid) return;
    if (!send) {
      final issue = newPasswordError(password.text, repeat.text);
      if (issue != null || code.text.trim().isEmpty) {
        setState(() => error = issue ?? 'Enter the code from your email.');
        return;
      }
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (send) {
        await auth.reauthenticate();
        if (mounted) {
          code.clear();
          setState(() => sent = true);
        }
      } else {
        await auth.updateUser(
          UserAttributes(password: password.text, nonce: code.text.trim()),
        );
        if (!mounted || auth.currentUser?.id != uid) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Password updated. You can sign in with email and password.',
            ),
          ),
        );
        Navigator.pop(context);
      }
    } catch (_) {
      if (mounted)
        setState(
          () => error = send
              ? 'Could not send a code. Check your connection and try again later.'
              : 'Password update failed. Check your code and try a new password.',
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Account password')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          sent ? 'Enter the verification code sent to your account email.' : 'Verify your email to set or change your Click password. Google sign-in stays available.',
        ),
        if (sent) ...[
          TextField(
            controller: code,
            enabled: !busy,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            decoration: const InputDecoration(labelText: 'Verification code'),
          ),
          for (final field in [password, repeat])
            TextField(
              controller: field,
              enabled: !busy,
              obscureText: true,
              enableSuggestions: false,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: field == password
                    ? 'New password (12+ characters)'
                    : 'Confirm password',
              ),
            ),
        ],
        const SizedBox(height: 20),
        if (error != null)
          Text(error!, style: const TextStyle(color: Colors.redAccent)),
        FilledButton(
          onPressed: busy ? null : () => submit(send: !sent),
          child: Text(
            busy
                ? 'Please wait…'
                : sent
                ? 'Save password'
                : 'Send verification code',
          ),
        ),
        if (sent)
          TextButton(
            onPressed: busy ? null : () => submit(send: true),
            child: const Text('Resend code'),
          ),
      ],
    ),
  );
}
