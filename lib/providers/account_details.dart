import 'package:supabase_flutter/supabase_flutter.dart';

typedef ProfileFields = Map<String, dynamic>;

abstract interface class ProfileStore {
  Future<ProfileFields?> read();
  Future<void> save(ProfileFields fields, {bool initial = false});
}

class AccountDetails implements ProfileStore {
  final SupabaseClient client;
  final String id;
  AccountDetails(this.client, this.id);
  void check() {
    if (client.auth.currentUser?.id != id) throw StateError('Account changed');
  }

  @override
  Future<ProfileFields?> read() async {
    check();
    final row = await client
        .from('click_profile_details')
        .select('mobile,date_of_birth,gender,avatar')
        .eq('user_id', id)
        .maybeSingle();
    check();
    return row;
  }

  @override
  Future<void> save(ProfileFields fields, {bool initial = false}) async {
    check();
    await client
        .from('click_profile_details')
        .upsert(
          {...fields, 'user_id': id},
          onConflict: 'user_id',
          ignoreDuplicates: initial,
        );
    check();
  }
}
