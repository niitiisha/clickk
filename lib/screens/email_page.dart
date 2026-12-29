import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> _send(String address) =>
    Supabase.instance.client.auth.signInWithOtp(
      email: address,
      shouldCreateUser: true,
      emailRedirectTo: 'com.nitisha.click://login-callback/',
    );

Future<bool> _verify(String address, String code) async {
  final result = await Supabase.instance.client.auth.verifyOTP(
    email: address,
    token: code,
    type: OtpType.email,
  );
  return result.session != null;
}

class EmailPage extends StatefulWidget {
  const EmailPage({super.key, this.send = _send, this.verify = _verify});
  final Future<void> Function(String) send;
  final Future<bool> Function(String, String) verify;
  @override
  State<EmailPage> createState() => _EmailPageState();
}

class _EmailPageState extends State<EmailPage> {
  final email = TextEditingController(), code = TextEditingController();
  String? sentTo, error;
  bool busy = false;
  Timer? timer;
  int seconds = 0;
  StreamSubscription<AuthState>? listener;

  @override
  void initState() {
    super.initState();
    if (widget.send == _send) {
      listener = Supabase.instance.client.auth.onAuthStateChange.listen(
        (event) {
          if (event.event == AuthChangeEvent.signedIn &&
              event.session != null) {
            finish();
          }
        },
        onError: (Object _) {
          if (mounted) {
            setState(() => error = 'Sign-in failed. Request a new code.');
          }
        },
      );
    }
  }

  void finish() {
    if (mounted && ModalRoute.of(context)?.isCurrent == true) {
      Navigator.pop(context);
    }
  }

  @override
  void dispose() {
    listener?.cancel();
    timer?.cancel();
    email.dispose();
    code.dispose();
    super.dispose();
  }

  void cooldown() {
    timer?.cancel();
    seconds = 60;
    timer = Timer.periodic(const Duration(seconds: 1), (t) {
      setState(() => seconds--);
      if (seconds == 0) t.cancel();
    });
  }

  Future<void> submit({bool resend = false}) async {
    if (busy || (resend && seconds > 0)) return;
    final address = sentTo ?? email.text.trim();
    final checking = sentTo != null && !resend;
    final token = code.text.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(address)) {
      setState(() => error = 'Enter a valid email address.');
      return;
    }
    if (checking && token.length < 6) {
      setState(() => error = 'Enter the full code from your email.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (checking) {
        if (await widget.verify(address, token)) {
          finish();
        } else {
          error = 'Check the code or request a new one.';
        }
      } else {
        await widget.send(address);
        if (!mounted) return;
        sentTo = address;
        code.clear();
        cooldown();
      }
    } on AuthException catch (e) {
      error = e.statusCode == '429'
          ? 'Too many attempts. Please wait before trying again.'
          : checking
          ? 'Invalid or expired code. Check it or request a new one.'
          : 'Could not send the email. Check the address and try again.';
    } catch (_) {
      error = 'Check your connection and try again.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final checking = sentTo != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Sign in to Click')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              checking ? 'Check your inbox' : 'Continue with email',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            Text(
              checking
                  ? 'Enter the one-time code sent to $sentTo. If you received a sign-in link instead, open it on this phone.'
                  : 'We’ll send a one-time sign-in email. New to Click? Verifying your email creates your account.',
            ),
            const SizedBox(height: 24),
            TextField(
              key: ValueKey(checking),
              controller: checking ? code : email,
              enabled: !busy,
              autocorrect: false,
              keyboardType: checking
                  ? TextInputType.number
                  : TextInputType.emailAddress,
              autofillHints: [
                checking ? AutofillHints.oneTimeCode : AutofillHints.email,
              ],
              inputFormatters: checking
                  ? [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(10),
                    ]
                  : null,
              decoration: InputDecoration(
                labelText: checking ? 'One-time code' : 'Email',
                border: const OutlineInputBorder(),
                errorText: error,
                errorMaxLines: 4,
              ),
              onSubmitted: (_) => submit(),
            ),
            const SizedBox(height: 20),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xff00a5eb),
                foregroundColor: Colors.black,
                minimumSize: const Size(0, 52),
              ),
              onPressed: busy ? null : () => submit(),
              child: Text(
                busy
                    ? 'Please wait…'
                    : checking
                    ? 'Verify code'
                    : 'Send code',
              ),
            ),
            if (checking) ...[
              TextButton(
                onPressed: busy || seconds > 0
                    ? null
                    : () => submit(resend: true),
                child: Text(
                  seconds > 0 ? 'Resend in ${seconds}s' : 'Resend code',
                ),
              ),
              TextButton(
                onPressed: busy
                    ? null
                    : () => setState(() {
                        timer?.cancel();
                        sentTo = null;
                        code.clear();
                        error = null;
                      }),
                child: const Text('Use a different email'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
