import '../widgets/username_field.dart';

import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/settings_provider.dart';
import 'settings_screen.dart' show ClickProfileAvatar, portraitOptions;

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

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _mobile, _email, _gender;
  DateTime? _birthDate;
  late String _avatar;
  late final TextEditingController _username;
  String? _usernameError;
  bool _saving = false;
  StreamSubscription<AuthState>? _changes;
  bool sending = false;
  Future<void> changeEmail() async {
    final auth = Supabase.instance.client.auth;
    final uid = context.read<SettingsProvider>().accountId;
    String next = '';
    final address = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Change email'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Check your current and new inboxes for confirmation links. Your Google account stays the same.',
              ),
              TextField(
                autofocus: true,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                decoration: const InputDecoration(labelText: 'New email'),
                onChanged: (v) => next = v.trim(),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, next),
            child: const Text('Send verification'),
          ),
        ],
      ),
    );
    if (!mounted ||
        address == null ||
        uid == null ||
        auth.currentUser?.id != uid)
      return;
    final messenger = ScaffoldMessenger.of(context);
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(address) ||
        address.toLowerCase() == _email.text.toLowerCase()) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Enter a different, valid email address.'),
        ),
      );
      return;
    }
    setState(() => sending = true);
    try {
      await auth.updateUser(
        UserAttributes(email: address),
        emailRedirectTo: 'com.nitisha.click://login-callback/',
      );
      if (mounted)
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Check both inboxes to confirm your change.'),
          ),
        );
    } catch (_) {
      if (mounted)
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              'Could not request a change. Check the address or try again later.',
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsProvider>();
    _username = TextEditingController(text: settings.username);
    _mobile = TextEditingController(text: settings.mobile);
    _email = TextEditingController(text: settings.email);
    if (settings.liveEmail != null && settings.accountId != null) {
      final auth = Supabase.instance.client.auth;
      _changes = auth.onAuthStateChange.listen((event) {
        if (mounted && event.session?.user.id == settings.accountId)
          _email.text = settings.email;
      }, onError: (_) {});
      auth.refreshSession().ignore();
    }
    _gender = TextEditingController(text: settings.gender);
    _birthDate = settings.birthDate;
    _nameController = TextEditingController(text: settings.name);
    _avatar = settings.avatar;
  }

  @override
  void dispose() {
    _username.dispose();
    _mobile.dispose();
    _changes?.cancel();
    _email.dispose();
    _gender.dispose();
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
      if (settings.accountId != null && _username.text != settings.username) {
        try {
          await settings.setUsername(_username.text);
        } on FormatException catch (e) {
          if (mounted)
            setState(() {
              _usernameError = e.message;
              _saving = false;
            });
          return;
        }
      }
      await settings.saveDetails(
        mobile: _mobile.text,
        email: settings.accountId == null ? _email.text : "",
        birthDate: _birthDate,
        gender: _gender.text,
      );
      if (name != settings.name || settings.namePending) {
        await settings.setName(name);
      }
      if (_avatar != settings.avatar) {
        await settings.setAvatar(_avatar);
      }

      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (error) {
      debugPrint('Could not update profile');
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

  Widget _detail(
    String label,
    TextEditingController controller,
    TextInputType type,
  ) => TextField(
    controller: controller,
    enabled: !_saving,
    readOnly:
        controller == _email &&
        context.read<SettingsProvider>().accountId != null,
    keyboardType: type,
    autocorrect: false,
    cursorColor: _tab,
    style: const TextStyle(color: Colors.white),
    decoration: _fieldDecoration(label).copyWith(
      suffixIcon:
          controller == _email &&
              context.read<SettingsProvider>().accountId != null
          ? TextButton(
              onPressed: sending ? null : changeEmail,
              child: const Text("Change", style: TextStyle(color: _tab)),
            )
          : null,
      hintText: 'Not set',
      hintStyle: const TextStyle(color: _muted),
    ),
  );

  Future<void> _pickDate() async {
    FocusScope.of(context).unfocus();
    final date = await showDatePicker(
      context: context,
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      initialDate: _birthDate,
      initialDatePickerMode: _birthDate == null
          ? DatePickerMode.year
          : DatePickerMode.day,
      builder: (context, child) => Theme(
        data: ThemeData.dark().copyWith(
          colorScheme: const ColorScheme.dark(primary: _tab),
        ),
        child: child!,
      ),
    );
    if (mounted && date != null) setState(() => _birthDate = date);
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
                            if (context.read<SettingsProvider>().accountId !=
                                null) ...[
                              UsernameField(
                                controller: _username,
                                enabled: !_saving,
                                decoration: _fieldDecoration('Username'),
                                saveError: _usernameError,
                                onEdit: () {
                                  if (_usernameError != null)
                                    setState(() => _usernameError = null);
                                },
                                check: (candidate) async {
                                  final client = Supabase.instance.client;
                                  if (client.auth.currentUser?.id !=
                                      context
                                          .read<SettingsProvider>()
                                          .accountId)
                                    throw StateError('Account changed');
                                  return await client.rpc(
                                    'click_username_available',
                                    params: {'candidate': candidate},
                                  ) as bool;
                                },
                              ),
                              const SizedBox(height: 18),
                            ],
                            _detail('Mobile', _mobile, TextInputType.phone),
                            const SizedBox(height: 18),
                            _detail(
                              'Email',
                              _email,
                              TextInputType.emailAddress,
                            ),
                            const SizedBox(height: 18),
                            InkWell(
                              onTap: _saving ? null : _pickDate,
                              child: InputDecorator(
                                decoration: _fieldDecoration('Date of birth')
                                    .copyWith(
                                      suffixIcon: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          if (_birthDate != null)
                                            IconButton(
                                              tooltip: 'Clear birth date',
                                              onPressed: _saving
                                                  ? null
                                                  : () => setState(
                                                      () => _birthDate = null,
                                                    ),
                                              icon: const Icon(
                                                CupertinoIcons.xmark_circle,
                                                color: _muted,
                                                size: 19,
                                              ),
                                            ),
                                          const Padding(
                                            padding: EdgeInsets.only(
                                              right: 18,
                                              left: 10,
                                            ),
                                            child: Icon(
                                              CupertinoIcons.calendar,
                                              color: _muted,
                                              size: 19,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                child: Text(
                                  _birthDate == null
                                      ? 'Not set'
                                      : MaterialLocalizations.of(context)
                                            .formatCompactDate(_birthDate!),
                                  style: TextStyle(
                                    color: _birthDate == null
                                        ? _muted
                                        : Colors.white,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 18),
                            _detail('Gender', _gender, TextInputType.text),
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
                    backgroundColor: _tab,
                    foregroundColor: Colors.black,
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
      debugPrint('Could not save name');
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
      debugPrint('Could not save avatar');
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
    final options = portraitOptions.entries.toList(growable: false);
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
