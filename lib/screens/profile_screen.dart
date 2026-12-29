import 'account_password.dart';
import 'login_sheet.dart';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/settings_provider.dart';
import '../widgets/app_update_card.dart';
import 'clicks_screen.dart';
import 'edit_profile_screen.dart';
import 'saved_poses_screen.dart';
import 'settings_screen.dart'
    show ClickCardTitle, ClickProfileAvatar, SettingsScreen;

const _background = Color(0xFF0F0F0F);
const _cardColor = Color(0xFF1D1F21);
const _borderColor = Color(0xFF303235);
const _muted = Color(0xFFB5B5BF);
const _logoutColor = Color(0xFFFF8B8B);

// This is the screen that HomeScreen imports.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, required this.onBack, this.onLogout});

  final VoidCallback onBack;
  final VoidCallback? onLogout;

  void _push(BuildContext context, Widget screen) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final name = settings.name.trim();

    return Scaffold(
      backgroundColor: _background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Stack(
              alignment: Alignment.center,
              children: [
                if (settings.username.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 52),
                    child: Text(
                      settings.username.toLowerCase(),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color.fromARGB(255, 255, 255, 255),
                        fontWeight: FontWeight.w900,
                        fontSize: 24,
                      ),
                    ),
                  ),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: IconButton(
                    onPressed: onBack,
                    tooltip: 'Back to camera',
                    style: IconButton.styleFrom(
                      foregroundColor: Colors.white,
                      minimumSize: const Size.square(35),
                      shape: const CircleBorder(
                        side: BorderSide(color: _borderColor),
                      ),
                    ),
                    icon: const Icon(CupertinoIcons.arrow_right, size: 23),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _ProfileCard(
              child: InkWell(
                // The entire card opens Your Profile.
                onTap: () => _push(context, const EditProfileScreen()),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
                  child: Row(
                    children: [
                      ClickProfileAvatar(
                        avatar: settings.avatar,
                        name: name,
                        size: 72,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name.isEmpty ? 'Your name' : name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                              ),
                            ),

                            const SizedBox(height: 4),
                            const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    'Edit profile',
                                    style: TextStyle(
                                      color: _muted,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                                SizedBox(width: 2),
                                ExcludeSemantics(
                                  child: Text(
                                    '▸',
                                    style: TextStyle(
                                      color: _muted,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(
                        CupertinoIcons.chevron_right,
                        color: _muted,
                        size: 17,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            const AppUpdateCard(),
            _ProfileCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const ClickCardTitle('Your space'),
                  _ProfileOption(
                    icon: CupertinoIcons.photo_on_rectangle,
                    title: 'Your clicks',
                    onTap: () => _push(context, const ClicksScreen()),
                  ),
                  const _RowDivider(),
                  _ProfileOption(
                    icon: CupertinoIcons.heart,
                    title: 'Saved poses',
                    onTap: () =>
                        _push(context, SavedPosesScreen(onPoseUsed: onBack)),
                  ),
                  const _RowDivider(),
                  _ProfileOption(
                    icon: CupertinoIcons.gear,
                    title: 'Settings',
                    onTap: () => _push(context, const SettingsScreen()),
                  ),
                  const SizedBox(height: 4),
                ],
              ),
            ),
            const SizedBox(height: 20),
            _ProfileCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const ClickCardTitle('Account'),
                  _AccountTile(onLogout: onLogout),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: _borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

class _ProfileOption extends StatelessWidget {
  const _ProfileOption({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 18),
      leading: Icon(icon, color: _muted, size: 23),
      title: Text(
        title,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 16,
          fontWeight: FontWeight.w500,
        ),
      ),
      trailing: const Icon(
        CupertinoIcons.chevron_right,
        color: _muted,
        size: 16,
      ),
      onTap: onTap,
    );
  }
}

class _RowDivider extends StatelessWidget {
  const _RowDivider();

  @override
  Widget build(BuildContext context) {
    return const Divider(
      height: 1,
      thickness: 1,
      indent: 56,
      endIndent: 18,
      color: _borderColor,
    );
  }
}

class _AccountTile extends StatefulWidget {
  const _AccountTile({this.onLogout});
  final VoidCallback? onLogout;
  @override
  State<_AccountTile> createState() => _AccountTileState();
}

class _AccountTileState extends State<_AccountTile> {
  final auth = Supabase.instance.client.auth;
  bool busy = false;
  Future<void> changeAccount() async {
    if (busy) return;
    final loggingOut = auth.currentSession != null;
    setState(() => busy = true);
    try {
      if (loggingOut) {
        if (!await confirmGalleryReset(context, logout: true) || !mounted)
          return;
        await auth.signOut(scope: SignOutScope.local);
        if (mounted) widget.onLogout?.call();
      } else {
        await showLoginOptions(context);
      }
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              loggingOut
                  ? 'Could not log out. Please try again.'
                  : 'Google sign-in failed. Please try again.',
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: auth.onAuthStateChange,
    builder: (context, snapshot) {
      final user = auth.currentSession?.user;
      return Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (user?.email != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  user!.email!,
                  style: const TextStyle(color: _muted),
                ),
              ),
            if (user?.emailConfirmedAt != null)
              TextButton.icon(
                onPressed: busy
                    ? null
                    : () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const AccountPassword(),
                        ),
                      ),
                icon: const Icon(Icons.lock_outline),
                label: const Text('Set or change password'),
              ),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 50),
                backgroundColor: user == null
                    ? const Color(0xff00a5eb)
                    : _logoutColor.withValues(alpha: .12),
                foregroundColor: user == null ? Colors.black : _logoutColor,
              ),
              onPressed: busy ? null : changeAccount,
              icon: Icon(user == null ? Icons.login : Icons.logout),
              label: Text(user == null ? 'Login' : 'Log out'),
            ),
          ],
        ),
      );
    },
  );
}
