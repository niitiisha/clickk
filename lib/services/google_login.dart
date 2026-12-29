import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:google_sign_in_ios/google_sign_in_ios.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _iosId =
    '733469260924-07202a33p16jji6iijbksa6f5c07lvrb.apps.googleusercontent.com';
const _webId =
    '733469260924-65dmbfp4if5rrlu9mmo31mqdtfdqoho3.apps.googleusercontent.com';
bool _active = false;

Future<void> signInToClick() async {
  if (_active) return;
  _active = true;
  try {
    final auth = Supabase.instance.client.auth;
    if (!Platform.isIOS) {
      final opened = await auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: 'com.nitisha.click://login-callback/',
      );
      if (!opened) throw StateError('Browser unavailable');
      return;
    }
    // The iOS adapter takes a nonce at initialization. Scope it to one attempt.
    final nonce = auth.generateRawNonce();
    final google = GoogleSignInIOS();
    await google.init(
      InitParameters(
        clientId: _iosId,
        serverClientId: _webId,
        nonce: sha256.convert(utf8.encode(nonce)).toString(),
      ),
    );
    final account = await google.authenticate(const AuthenticateParameters());
    final idToken = account.authenticationTokens.idToken;
    if (idToken == null || idToken.isEmpty)
      throw StateError('No Google ID token');
    await auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: idToken,
      nonce: nonce,
    );
  } on GoogleSignInException catch (error) {
    if (error.code != GoogleSignInExceptionCode.canceled) rethrow;
  } finally {
    _active = false;
  }
}
