import 'providers/username.dart';
import 'providers/account_details.dart';
import 'providers/account_name.dart';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show Supabase, AuthState;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'providers/overlay_provider.dart';
import 'providers/saved_poses_provider.dart'; // NEW: SAVED POSES
import 'screens/welcome_screen.dart';
import 'providers/settings_provider.dart'; // NEW: SETTINGS
import 'providers/clicks_provider.dart'; // NEW: CLICKS

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  await Supabase.initialize(
    url: 'https://bpvkgdynnkehvhwajjyb.supabase.co',
    publishableKey: 'sb_publishable_uUtgfa6QMpyouoLUShY_cw_a6BS_xiu',
    debug: false,
  );
  final prefs = await SharedPreferences.getInstance();
  final returning = hasCompletedSetup(prefs);
  runApp(ClickApp(returning: returning));
}

class ClickApp extends StatefulWidget {
  const ClickApp({super.key, required this.returning});
  final bool returning;
  @override
  State<ClickApp> createState() => _ClickAppState();
}

class _ClickAppState extends State<ClickApp> {
  late bool poster = widget.returning;
  late final events = Supabase.instance.client.auth.onAuthStateChange;

  @override
  Widget build(BuildContext context) {
    final auth = Supabase.instance.client.auth;
    return StreamBuilder<AuthState>(
      stream: events,
      builder: (context, snapshot) {
        final user = auth.currentUser;
        final names = user == null ? null : AccountName(auth, user.id);
        return MultiProvider(
          key: ValueKey(user?.id),
          providers: [
            ChangeNotifierProvider(create: (_) => OverlayProvider()),
            ChangeNotifierProvider(
              lazy: false,
              create: (_) => SavedPosesProvider(accountId: user?.id)..load(),
            ),
            ChangeNotifierProvider(
              lazy: false,
              create: (_) => ClicksProvider(accountId: user?.id)..load(),
            ),
            ChangeNotifierProvider(
              lazy: false,
              create: (_) => SettingsProvider(
                accountId: user?.id,
                authEmail: user?.email,
                store: user == null
                    ? null
                    : AccountDetails(Supabase.instance.client, user.id),
                usernameRequest: user == null
                    ? null
                    : (value) => accountUsername(user.id, value),
                readName: names?.read,
                writeName: names?.write,
                liveEmail: () => auth.currentUser?.id == user?.id
                    ? auth.currentUser?.email
                    : null,
              )..load(),
            ),
          ],
          child: MaterialApp(
            title: 'Click',
            debugShowCheckedModeBanner: false,
            theme: ThemeData.dark(),
            home: poster
                ? LaunchPoster(onOpen: () => setState(() => poster = false))
                : WelcomeGate(
                    user: user,
                    failed: snapshot.hasError,
                    returning:
                        widget.returning ||
                        snapshot.data?.event.name == "signedOut",
                  ),
          ),
        );
      },
    );
  }
}
