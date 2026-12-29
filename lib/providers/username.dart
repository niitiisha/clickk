import 'package:supabase_flutter/supabase_flutter.dart';

String normalizeUsername(String value) {
  final name = value.replaceFirst(RegExp(r'^@'), '').toLowerCase();
  if (RegExp(r'[^a-z0-9_]').hasMatch(name)) {
    throw const FormatException(
      'Only letters, numbers and underscores are allowed.',
    );
  }
  if (name.length < 3 || name.length > 20) {
    throw const FormatException(
      'Use 3–20 letters (a–z), numbers or underscores.',
    );
  }
  return name;
}

Future<String> accountUsername(String id, String? requested) async {
  final client = Supabase.instance.client;
  if (client.auth.currentUser?.id != id) throw StateError('Account changed');
  try {
    final result = await client.rpc(
      'click_username',
      params: {'requested': requested},
    );
    if (client.auth.currentUser?.id != id) throw StateError('Account changed');
    return result as String;
  } on PostgrestException catch (e) {
    if (e.code == '23505')
      throw const FormatException('That username is taken. Try another.');
    rethrow;
  }
}
