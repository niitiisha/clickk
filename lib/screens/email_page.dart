import 'account_password.dart';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _blue = Color(0xff00a5eb);

class EmailPage extends StatefulWidget {
  const EmailPage();
  @override
  State<EmailPage> createState() => EmailPageState();
}

class EmailPageState extends State<EmailPage> {
  final email = TextEditingController(), password = TextEditingController();
  bool create = false, busy = false;
  String? message;
  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy) return;
    final address = email.text.trim();
    if (!address.contains('@') || password.text.isEmpty) {
      setState(() => message = 'Enter your email and password.');
      return;
    }
    if (create) {
      final issue = newPasswordError(password.text, password.text);
      if (issue != null) {
        setState(() => message = issue);
        return;
      }
    }
    setState(() {
      busy = true;
      message = null;
    });
    try {
      final auth = Supabase.instance.client.auth;
      final result = create
          ? await auth.signUp(
              email: address,
              password: password.text,
              emailRedirectTo: 'com.nitisha.click://login-callback/',
            )
          : await auth.signInWithPassword(
              email: address,
              password: password.text,
            );
      if (!mounted) return;
      if (result.session != null) {
        Navigator.pop(context);
        return;
      }
      message = 'Check your email to confirm your account, then sign in.';
      create = false;
    } on AuthException catch (e) {
      message = e.message;
    } catch (_) {
      message = 'Check your connection and try again.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(create ? 'Create account' : 'Sign in to Click')),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        TextField(
          controller: email,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          decoration: const InputDecoration(labelText: 'Email'),
        ),
        TextField(
          controller: password,
          obscureText: true,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(
            labelText: create ? 'Password (12+ characters)' : 'Password',
          ),
        ),
        const SizedBox(height: 24),
        if (message != null) Text(message!),
        FilledButton(
          onPressed: busy ? null : submit,
          style: FilledButton.styleFrom(
            backgroundColor: _blue,
            foregroundColor: Colors.black,
          ),
          child: Text(
            busy
                ? 'Please wait…'
                : create
                ? 'Create account'
                : 'Sign in',
          ),
        ),
        TextButton(
          onPressed: busy
              ? null
              : () => setState(() {
                  create = !create;
                  message = null;
                }),
          child: Text(
            create ? 'Already registered? Sign in' : 'Create an account',
          ),
        ),
      ],
    ),
  );
}
