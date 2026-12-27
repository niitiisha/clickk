import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/settings_provider.dart';
import 'settings_screen.dart' show ClickProfileAvatar;

// ---------- Page colors ----------
const _background = Color(0xFF0F0F0F);
const _cardColor = Color(0xFF1D1F21);
const _borderColor = Color(0xFF414146);
const _muted = Color(0xFFB5B5BF);
const _accent = Color(0xFFFF8B8B);

// ---------- Tray colors (same as the Settings tray) ----------
const _trayBackground = Color.fromARGB(255, 11, 12, 16);
const _trayCard = Color.fromARGB(255, 35, 35, 35);
const _trayBorder = Color.fromARGB(255, 65, 65, 70);
const _tab = Color.fromARGB(255, 0, 165, 235);

// Avatar keys and labels for the tray grid.
// Keep these keys the same as the avatars in settings_screen.dart.
const _avatarOptions = <String, String>{
  'camera': 'Camera',
  'film': 'Film roll',
  'focus': 'Focus',
  'cat': 'Pet',
  'flash': 'Flash',
  'mountains': 'Mountains',
};

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final TextEditingController _nameController;
  late String _avatar;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsProvider>();
    _nameController = TextEditingController(text: settings.name);
    _avatar = settings.avatar;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  /// Opens this page's own avatar tray (same UI as Settings).
  /// The tray saves directly, so afterwards we copy the saved values here.
  Future<void> _chooseAvatar() async {
    FocusScope.of(context).unfocus();

    final settings = context.read<SettingsProvider>();
    final nameBefore = settings.name;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      enableDrag: false, // The tray's own handle controls expansion.
      useSafeArea: true,
      backgroundColor: _trayBackground,
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (_) => _AvatarTray(initialAvatar: _avatar),
    );

    if (!mounted) return;

    setState(() {
      _avatar = settings.avatar;

      // Only replace the typed name if "Edit name" in the tray changed it.
      if (settings.name != nameBefore) {
        final saved = settings.name;
        _nameController.value = TextEditingValue(
          text: saved,
          selection: TextSelection.collapsed(offset: saved.length),
        );
      }
    });
  }

  Future<void> _updateProfile() async {
    if (_saving) return;

    FocusScope.of(context).unfocus();
    final settings = context.read<SettingsProvider>();
    final name = _nameController.text.trim();

    setState(() => _saving = true);

    try {
      if (name != settings.name) {
        await settings.setName(name);
      }
      if (_avatar != settings.avatar) {
        await settings.setAvatar(_avatar);
      }

      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (error) {
      debugPrint('Could not update profile: $error');
      if (!mounted) return;

      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save all changes. Please try again.'),
        ),
      );
    }
  }

  InputDecoration _fieldDecoration(String label) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: _borderColor),
    );

    return InputDecoration(
      labelText: label,
      floatingLabelBehavior: FloatingLabelBehavior.always,
      labelStyle: const TextStyle(color: _muted),
      floatingLabelStyle: const TextStyle(color: _muted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      border: border,
      enabledBorder: border,
      disabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: const BorderSide(color: _accent),
      ),
    );
  }

  Widget _placeholderField(String label, {Widget? trailing}) {
    return InputDecorator(
      decoration: _fieldDecoration(label),
      child: Row(
        children: [
          const Expanded(
            child: Text('Not set', style: TextStyle(color: _muted)),
          ),
          if (trailing != null) trailing,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _background,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        title: const Text(
          'Your Profile',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(CupertinoIcons.arrow_left),
          onPressed: _saving ? null : () => Navigator.of(context).maybePop(),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
                children: [
                  Stack(
                    alignment: Alignment.topCenter,
                    children: [
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(top: 58),
                        padding: const EdgeInsets.fromLTRB(16, 78, 16, 20),
                        decoration: BoxDecoration(
                          color: _cardColor,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextField(
                              controller: _nameController,
                              enabled: !_saving,
                              maxLength: 30,
                              textCapitalization: TextCapitalization.words,
                              textInputAction: TextInputAction.done,
                              style: const TextStyle(color: Colors.white),
                              decoration: _fieldDecoration('Name')
                                  .copyWith(counterText: ''),
                              onChanged: (_) => setState(() {}),
                            ),
                            const SizedBox(height: 18),
                            _placeholderField('Mobile'),
                            const SizedBox(height: 18),
                            _placeholderField('Email'),
                            const SizedBox(height: 18),
                            _placeholderField(
                              'Date of birth',
                              trailing: const Icon(
                                CupertinoIcons.calendar,
                                color: _muted,
                                size: 19,
                              ),
                            ),
                            const SizedBox(height: 18),
                            _placeholderField(
                              'Anniversary',
                              trailing: const Icon(
                                CupertinoIcons.calendar,
                                color: _muted,
                                size: 19,
                              ),
                            ),
                            const SizedBox(height: 18),
                            _placeholderField('Gender'),
                            const SizedBox(height: 12),
                            const Text(
                              'Only name and avatar can be edited for now.',
                              style: TextStyle(color: _muted, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      SizedBox.square(
                        dimension: 116,
                        child: Stack(
                          children: [
                            ClickProfileAvatar(
                              avatar: _avatar,
                              name: _nameController.text,
                              size: 112,
                            ),
                            PositionedDirectional(
                              end: 0,
                              bottom: 0,
                              child: IconButton(
                                tooltip: 'Change avatar',
                                onPressed: _saving ? null : _chooseAvatar,
                                style: IconButton.styleFrom(
                                  backgroundColor: _cardColor,
                                  foregroundColor: _tab,
                                  shape: const CircleBorder(
                                    side: BorderSide(color: _borderColor),
                                  ),
                                ),
                                icon: const Icon(Icons.edit_outlined, size: 21),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _saving ? null : _updateProfile,
                  style: FilledButton.styleFrom(
                    backgroundColor: _borderColor,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 52),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(_saving ? 'Saving…' : 'Update profile'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ======================= AVATAR TRAY =======================
// Same UI and behaviour as the tray from the previous Settings page.

class _AvatarTray extends StatefulWidget {
  const _AvatarTray({required this.initialAvatar});

  final String initialAvatar;

  @override
  State<_AvatarTray> createState() => _AvatarTrayState();
}

class _AvatarTrayState extends State<_AvatarTray> {
  late String _selected = widget.initialAvatar;
  bool _saving = false;
  String? _error;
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
    final settings = context.read<SettingsProvider>();
    var draft = settings.name;

    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _trayCard,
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

    try {
      await settings.setName(result);
      if (mounted) setState(() => _error = null);
    } catch (error) {
      debugPrint('Could not save name: $error');
      if (mounted) setState(() => _error = 'Could not save your name.');
    }
  }

  Future<void> _saveAvatar() async {
    if (_saving) return;

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await context.read<SettingsProvider>().setAvatar(_selected);
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      debugPrint('Could not save avatar: $error');
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not save your avatar. Try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.sizeOf(context).height;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      height: screenHeight * (_expanded ? 1.0 : 0.5),
      child: _buildTray(context),
    );
  }

  Widget _buildTray(BuildContext context) {
    final name = context.watch<SettingsProvider>().name;
    final options = _avatarOptions.entries.toList(growable: false);
    final usingInitials = _selected == 'initials';

    const columns = 4;
    const spacing = 10.0;

    // Always show at least eight slots and complete the last row.
    final rows = math.max(2, (options.length / columns).ceil());
    final slotCount = rows * columns;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Drag or tap the handle to resize the tray.
            Semantics(
              button: true,
              label: _expanded ? 'Collapse avatar tray' : 'Expand avatar tray',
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
                  final circleSize = math.min(cellWidth, cellHeight);

                  return GridView.builder(
                    primary: false,
                    padding: EdgeInsets.zero,
                    itemCount: slotCount,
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
                              width: circleSize,
                              height: circleSize,
                              decoration: BoxDecoration(
                                color: _trayCard,
                                shape: BoxShape.circle,
                                border: Border.all(color: _trayBorder),
                              ),
                            ),
                          ),
                        );
                      }

                      final entry = options[index];
                      final selected = _selected == entry.key;

                      return Semantics(
                        button: true,
                        selected: selected,
                        label: entry.value,
                        child: Center(
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: _saving
                                ? null
                                : () => setState(() => _selected = entry.key),
                            child: ClickProfileAvatar(
                              avatar: entry.key,
                              name: name,
                              size: circleSize,
                              selected: selected,
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),

            // Fixed footer: these controls do not scroll with the grid.
            const SizedBox(height: 8),
            const Divider(height: 1, color: _trayBorder),
            const SizedBox(height: 8),
            if (_error != null) ...[
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFFFFA09B)),
              ),
              const SizedBox(height: 6),
            ],
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    selected: usingInitials,
                    child: OutlinedButton(
                      onPressed: _saving
                          ? null
                          : () => setState(() => _selected = 'initials'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(0, 48),
                        side: BorderSide(color: usingInitials ? _tab : _muted),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          ClickProfileAvatar(
                            avatar: 'initials',
                            name: name,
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
                    onPressed: _saving ? null : _saveAvatar,
                    style: FilledButton.styleFrom(
                      backgroundColor: _tab,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      _saving ? 'Saving…' : 'Save avatar',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ),
            Center(
              child: TextButton(
                onPressed: _saving ? null : _editName,
                style: TextButton.styleFrom(foregroundColor: _muted),
                child: const Text('Edit name'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
