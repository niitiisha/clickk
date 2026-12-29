import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/settings_provider.dart';

const _background = Color.fromARGB(255, 15, 15, 15);
const _card = Color.fromARGB(255, 35, 35, 35);
const _border = Color.fromARGB(255, 65, 65, 70);
const _muted = Color.fromRGBO(181, 181, 191, 1);
const _tab = Color.fromARGB(255, 0, 165, 235);
const _trayBackground = Color.fromARGB(255, 11, 12, 16);

const _sectionCardColor = Color.fromRGBO(29, 31, 33, 1);
const _sectionCardBorder = Color.fromRGBO(48, 50, 53, 1);

// Retain existing icon IDs for profiles saved before portraits were added.
const _avatars = <String, (IconData, Color, String)>{
  'camera': (Icons.photo_camera, Color(0xFFC9B5FF), 'Camera'),
  'film': (Icons.camera_roll, Color(0xFFFFB85C), 'Film roll'),
  'focus': (Icons.center_focus_strong, Color(0xFFA8EBD1), 'Focus'),
  'cat': (Icons.pets, Color(0xFF94CAFF), 'Pet'),
  'flash': (Icons.flash_on, Color(0xFFFF8983), 'Flash'),
  'mountains': (Icons.landscape, Color(0xFFFFD75D), 'Mountains'),
};

// Stable IDs identify the tile on each sheet, independent of tray order.
const portraitOptions = <String, String>{
  'f12': 'Silver earrings',
  'f5': 'Rose scarf',
  'f14': 'Daisy hat',
  'a4': 'Blue hoodie',
  'f9': 'Star earrings',
  'f4': 'Gold braids',
  'a6': 'Black shades',
  'f15': 'White headband',
  'f13': 'Lime headphones',
  'a2': 'Cream headphones',
  'f10': 'Navy turban',
  'a5': 'Orange beanie',
  'a3': 'Flower hat',
  'f8': 'Mint clips',
  'f6': 'Pink waves',
  'f3': 'Copper curls',
  'f1': 'Lavender buns',
  'a0': 'Silver star',
  'f2': 'Gold frames',
  'f11': 'Top knot',
  'a1': 'Bubblegum',
  'f0': 'Yellow shades',
  'a7': 'Blue cap',
  'f7': 'Purple sweater',
};

/// View a single tile. All badges share Flutter's two cached images.
class _Portrait extends StatelessWidget {
  const _Portrait(this.id, this.size);
  final String id;
  final double size;
  @override
  Widget build(BuildContext context) {
    final angled = id.startsWith('a');
    final index = int.parse(id.substring(1));
    final col = index % 4;
    final row = index ~/ 4;
    // The first sheet has circular artwork with captions below each portrait.
    final x = angled
        ? const [228.0, 630.0, 1033.0, 1437.0][col]
        : (col + .5) * 313.5;
    final y = angled ? const [216.0, 671.0][row] : (row + .5) * 313.5;
    final scale = size / (angled ? 375 : 309);
    return ClipOval(
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          children: [
            Positioned(
              left: size / 2 - x * scale,
              top: size / 2 - y * scale,
              width: (angled ? 1672 : 1254) * scale,
              height: (angled ? 941 : 1254) * scale,
              child: Image.asset(
                angled
                    ? 'assets/avatars/angled.png'
                    : 'assets/avatars/front.png',
                excludeFromSemantics: true,
                fit: BoxFit.fill,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _saveToggle(
    BuildContext context,
    Future<void> Function(bool) save,
    bool value,
  ) async {
    try {
      await save(value);
    } catch (error) {
      debugPrint('Could not save setting');
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save this setting.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final name = settings.name.trim();

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _background,
        foregroundColor: Colors.white,
        surfaceTintColor: _border,
        centerTitle: true,
        title: const Text(
          'Settings',
          style: TextStyle(fontSize: 21, fontWeight: FontWeight.w600),
        ),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(CupertinoIcons.chevron_left),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                children: [
                  // CHANGED: Read-only card. No heading, edit link, or tap.
                  _SettingsCard(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
                      child: Row(
                        children: [
                          ClickProfileAvatar(
                            avatar: settings.avatar,
                            name: name,
                            size: 58,
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              name.isEmpty ? 'Your profile' : name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 19,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  _SettingsCard(
                    title: 'Saving',
                    child: Column(
                      children: [
                        _ToggleRow(
                          icon: CupertinoIcons.photo_on_rectangle,
                          title: 'Save shots to Photos',
                          subtitle: 'Also keep a copy in Apple Photos',
                          value: settings.savePhotosToLibrary,
                          onChanged: (value) => _saveToggle(
                            context,
                            settings.setSavePhotosToLibrary,
                            value,
                          ),
                        ),
                        const Divider(
                          height: 1,
                          thickness: 1,
                          indent: 56,
                          endIndent: 18,
                          color: _sectionCardBorder,
                        ),
                        _ToggleRow(
                          icon: CupertinoIcons.link,
                          title: 'Save linked poses to Photos',
                          subtitle: 'For poses added from a link',
                          value: settings.saveLinkPosesToLibrary,
                          onChanged: (value) => _saveToggle(
                            context,
                            settings.setSaveLinkPosesToLibrary,
                            value,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  _SettingsCard(
                    title: 'Camera',
                    child: _ToggleRow(
                      icon: Icons.crop_free,
                      title: 'Keep pose after capture',
                      subtitle: 'Reuse the pose for your next shot',
                      value: settings.keepPoseAfterPhoto,
                      onChanged: (value) => _saveToggle(
                        context,
                        settings.setKeepPoseAfterPhoto,
                        value,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  _SettingsCard(
                    title: 'Storage',
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(18, 10, 18, 18),
                      child: Row(
                        children: [
                          Icon(Icons.storage_outlined, color: _muted, size: 28),
                          SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              settings.accountId == null
                                  ? 'Guest poses stay on this device. Signing in clears Your clicks. Save shots to Photos to keep them.'
                                  : 'Saved poses and collections sync to your account. Logging out clears Your clicks. Save shots to Photos to keep them.',
                              style: TextStyle(color: _muted, height: 1.4),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.only(top: 8, bottom: 12),
              child: Text(
                'Click · Version 1.0',
                style: TextStyle(color: _muted, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// CHANGED: Your Profile opens the original tray through this function.
// The tray returns a draft; it does not write to SettingsProvider.
Future<({String avatar, String name})?> showClickAvatarTray(
  BuildContext context, {
  required String initialAvatar,
  required String initialName,
}) {
  return showModalBottomSheet<({String avatar, String name})>(
    context: context,
    isScrollControlled: true,
    enableDrag: false,
    useSafeArea: true,
    backgroundColor: _trayBackground,
    clipBehavior: Clip.antiAlias,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (_) =>
        _AvatarSheet(initialAvatar: initialAvatar, initialName: initialName),
  );
}

class _AvatarSheet extends StatefulWidget {
  const _AvatarSheet({required this.initialAvatar, required this.initialName});

  final String initialAvatar;
  final String initialName;

  @override
  State<_AvatarSheet> createState() => _AvatarSheetState();
}

class _AvatarSheetState extends State<_AvatarSheet> {
  late String _selected = widget.initialAvatar;
  late String _name = widget.initialName;
  bool _expanded = false;
  double _handleDragDistance = 0;

  void _finishHandleDrag(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (_handleDragDistance < -24 || velocity < -250) {
      setState(() => _expanded = true);
    } else if (_handleDragDistance > 24 || velocity > 250) {
      setState(() => _expanded = false);
    }
  }

  Future<void> _editName() async {
    var draft = _name;

    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _card,
        title: const Text('Edit name'),
        content: TextFormField(
          initialValue: draft,
          autofocus: false,
          maxLength: 30,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(hintText: 'Enter your name'),
          onChanged: (value) => draft = value,
          onFieldSubmitted: (value) =>
              Navigator.of(dialogContext).pop(value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(draft.trim()),
            child: const Text('Save name'),
          ),
        ],
      ),
    );

    if (!mounted || result == null) return;
    setState(() => _name = result);
  }

  void _saveAvatar() {
    Navigator.of(context).pop((avatar: _selected, name: _name));
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.sizeOf(context).height;
    final options = portraitOptions.entries.toList(growable: false);
    final usingInitials = _selected == 'initials';

    const columns = 4;
    const spacing = 10.0;
    final rows = math.max(2, (options.length / columns).ceil());

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      height: screenHeight * (_expanded ? 1.0 : 0.5),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                button: true,
                label: _expanded
                    ? 'Collapse avatar tray'
                    : 'Expand avatar tray',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _expanded = !_expanded),
                  onVerticalDragStart: (_) => _handleDragDistance = 0,
                  onVerticalDragUpdate: (details) {
                    _handleDragDistance += details.primaryDelta ?? 0;
                  },
                  onVerticalDragEnd: _finishHandleDrag,
                  child: SizedBox(
                    height: 44,
                    child: Center(
                      child: Container(
                        width: 38,
                        height: 4,
                        decoration: BoxDecoration(
                          color: _muted,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const Text(
                'Choose an avatar',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Pick an icon for your Click profile',
                textAlign: TextAlign.center,
                style: TextStyle(color: _muted),
              ),
              const SizedBox(height: 10),

              // Only the avatar grid scrolls.
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final cellWidth =
                        (constraints.maxWidth - spacing * (columns - 1)) /
                        columns;
                    final cellHeight = math.min(
                      cellWidth,
                      math.max(48.0, (constraints.maxHeight - spacing) / 2),
                    );

                    return GridView.builder(
                      primary: false,
                      padding: EdgeInsets.zero,
                      itemCount: rows * columns,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        crossAxisSpacing: spacing,
                        mainAxisSpacing: spacing,
                        mainAxisExtent: cellHeight,
                      ),
                      itemBuilder: (context, index) {
                        if (index >= options.length) {
                          return ExcludeSemantics(
                            child: Center(
                              child: Container(
                                width: cellHeight,
                                height: cellHeight,
                                decoration: BoxDecoration(
                                  color: _card,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: _border),
                                ),
                              ),
                            ),
                          );
                        }

                        final entry = options[index];
                        return Semantics(
                          button: true,
                          selected: _selected == entry.key,
                          label: entry.value,
                          child: Center(
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () =>
                                  setState(() => _selected = entry.key),
                              child: ClickProfileAvatar(
                                avatar: entry.key,
                                name: _name,
                                size: cellHeight,
                                selected: _selected == entry.key,
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),

              // Fixed footer: stays visible while the grid scrolls.
              const SizedBox(height: 8),
              const Divider(height: 1, color: _border),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      selected: usingInitials,
                      child: OutlinedButton(
                        onPressed: () => setState(() => _selected = 'initials'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: const Size(0, 48),
                          side: BorderSide(
                            color: usingInitials ? _tab : _muted,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            ClickProfileAvatar(
                              avatar: 'initials',
                              name: _name,
                              size: 26,
                            ),
                            const SizedBox(width: 6),
                            const Flexible(
                              child: Text(
                                'Use initials',
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: _saveAvatar,
                      style: FilledButton.styleFrom(
                        backgroundColor: _tab,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(0, 48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'Save avatar',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ],
              ),
              Center(
                child: TextButton(
                  onPressed: _editName,
                  style: TextButton.styleFrom(foregroundColor: _muted),
                  child: const Text('Edit name'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shared avatar badge for Settings and Profile.
class ClickProfileAvatar extends StatelessWidget {
  const ClickProfileAvatar({
    super.key,
    required this.avatar,
    required this.name,
    required this.size,
    this.selected = false,
  });

  final String avatar;
  final String name;
  final double size;
  final bool selected;

  String get _initials {
    final words = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .take(1);

    return words.isEmpty
        ? '?'
        : words.map((word) => word.characters.first.toUpperCase()).join();
  }

  @override
  Widget build(BuildContext context) {
    final option = _avatars[avatar] ?? _avatars['camera']!;

    return SizedBox.square(
      dimension: size,
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: avatar == 'initials' ? _border : _card,
                border: Border.all(
                  color: selected ? _tab : _border,
                  width: selected ? 2.5 : 1,
                ),
              ),
              child: Center(
                child: portraitOptions.containsKey(avatar)
                    ? _Portrait(avatar, size - (selected ? 6 : 2))
                    : avatar == 'initials'
                    ? Text(
                        _initials,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: size * 0.34,
                          fontWeight: FontWeight.w600,
                        ),
                      )
                    : Stack(
                        alignment: Alignment.center,
                        children: [
                          if (avatar == 'camera')
                            Icon(
                              Icons.crop_free,
                              color: _tab,
                              size: size * 0.76,
                            ),
                          Icon(option.$1, color: option.$2, size: size * 0.53),
                        ],
                      ),
              ),
            ),
          ),
          if (selected)
            Positioned(
              right: 3,
              bottom: 3,
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: _tab,
                  shape: BoxShape.circle,
                  border: Border.all(color: _card, width: 2),
                ),
                child: const Icon(Icons.check, size: 15, color: Colors.black),
              ),
            ),
        ],
      ),
    );
  }
}

/// Shared heading for Settings and Profile.
class ClickCardTitle extends StatelessWidget {
  const ClickCardTitle(this.title, {super.key, this.showTab = true});

  final String title;
  final bool showTab;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(0, 16, 18, 6),
      child: Row(
        children: [
          if (showTab)
            Container(
              width: 4,
              height: 20,
              decoration: const BoxDecoration(
                color: _tab,
                borderRadius: BorderRadiusDirectional.only(
                  topEnd: Radius.circular(4),
                  bottomEnd: Radius.circular(4),
                ),
              ),
            ),
          SizedBox(width: showTab ? 14 : 18),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.4,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({this.title, required this.child});

  final String? title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final heading = title;

    return Material(
      color: _sectionCardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: _sectionCardBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [if (heading != null) ClickCardTitle(heading), child],
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile.adaptive(
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
      secondary: Icon(icon, color: Colors.white, size: 25),
      title: Text(
        title,
        style: const TextStyle(color: Colors.white, fontSize: 15),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(color: _muted, fontSize: 12),
      ),
      value: value,
      onChanged: onChanged,
      activeThumbColor: Colors.white,
      activeTrackColor: _tab,
      inactiveThumbColor: Colors.white,
      inactiveTrackColor: _border,
    );
  }
}
