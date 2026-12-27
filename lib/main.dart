import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'providers/overlay_provider.dart';
import 'providers/saved_poses_provider.dart'; // NEW: SAVED POSES
import 'screens/home_screen.dart';
import 'providers/settings_provider.dart'; // NEW: SETTINGS
import 'providers/clicks_provider.dart'; // NEW: CLICKS

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  runApp(
    // CHANGED: SAVED POSES: two providers now
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => OverlayProvider()),
        ChangeNotifierProvider(create: (_) => SavedPosesProvider()..load()),
        ChangeNotifierProvider(create: (_) => SettingsProvider()..load()),
        ChangeNotifierProvider(
          create: (_) => ClicksProvider()..load(),
        ), // NEW: CLICKS
      ],
      child: const ClickApp(),
    ),
  );
}

class ClickApp extends StatelessWidget {
  const ClickApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Click',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(),
      home: const HomeScreen(),
    );
  }
}
