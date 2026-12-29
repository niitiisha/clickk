import 'package:supabase_flutter/supabase_flutter.dart';

class AccountName {
  final GoTrueClient auth;
  final String id;
  AccountName(this.auth, this.id);

  void check() {
    if (auth.currentUser?.id != id) throw StateError('Account changed');
  }

  Future<String?> read() async {
    check();
    final user = (await auth.getUser()).user;
    check();
    if (user?.id != id) throw StateError('Account changed');
    final data = user?.userMetadata;
    final value = data?['click_display_name'];
    if (value is! String) return null;
    return value;
  }

  Future<void> write(String name) async {
    check();
    final result = await auth.updateUser(
      UserAttributes(data: {'click_display_name': name}),
    );
    check();
    if (result.user?.userMetadata?['click_display_name'] != name)
      throw StateError('Name not confirmed');
  }
}
