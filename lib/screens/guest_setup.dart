import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../providers/settings_provider.dart';
import 'settings_screen.dart' show portraitOptions, ClickProfileAvatar;

const _blue = Color(0xff00a5eb);

Future<bool> startProfileSetup(
  BuildContext context, {
  String suggestedName = "",
}) async {
  final profile = context.read<SettingsProvider>();
  await profile.load();
  final prefs = await SharedPreferences.getInstance();
  if (!context.mounted) return false;
  if (prefs.getBool(profile.setupKey) == true && profile.name.isNotEmpty)
    return true;
  final reduce = MediaQuery.disableAnimationsOf(context);
  return await Navigator.push<bool>(
        context,
        PageRouteBuilder<bool>(
          transitionDuration: reduce
              ? Duration.zero
              : const Duration(milliseconds: 430),
          pageBuilder: (_, __, ___) =>
              _ProfileSetup(profile, prefs, suggestedName),
          transitionsBuilder: (_, animation, __, child) => SlideTransition(
            position: Tween(begin: const Offset(0, 1), end: Offset.zero)
                .animate(
                  CurvedAnimation(
                    parent: animation,
                    curve: Curves.easeOutCubic,
                  ),
                ),
            child: child,
          ),
        ),
      ) ??
      false;
}

class _ProfileSetup extends StatefulWidget {
  const _ProfileSetup(this.profile, this.prefs, this.suggestedName);
  final String suggestedName;
  final SettingsProvider profile;
  final SharedPreferences prefs;
  @override
  State<_ProfileSetup> createState() => _ProfileSetupState();
}

class _ProfileSetupState extends State<_ProfileSetup> {
  late final name = TextEditingController(
    text: widget.profile.name.isEmpty
        ? widget.suggestedName.trim().characters.take(30).toString()
        : widget.profile.name,
  );
  final options = portraitOptions.entries.toList();
  bool choosing = false, busy = false;
  String? selected;
  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  void advance() {
    if (name.text.trim().isEmpty || busy) return;
    FocusScope.of(context).unfocus();
    setState(() => choosing = true);
  }

  Future<void> finish({bool skip = false}) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await widget.profile.setName(name.text.trim());
      await widget.profile.setAvatar(
        skip ? 'initials' : selected ?? 'initials',
      );
      if (!await widget.prefs.setBool(widget.profile.setupKey, true))
        throw StateError('Could not save setup');
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (!mounted) return;
      setState(() => busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save your profile. Please try again.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 440);
    return Scaffold(
      backgroundColor: const Color(0xff020a14),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(-.2, -.55),
            radius: .95,
            colors: [Color(0xff0b3047), Color(0xff020a14)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: IconButton(
                  tooltip: 'Back',
                  icon: const Icon(Icons.arrow_back_ios_new_rounded),
                  onPressed: busy
                      ? null
                      : () {
                          if (choosing) {
                            setState(() => choosing = false);
                          } else {
                            Navigator.pop(context, false);
                          }
                        },
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, c) {
                    final compact = c.maxHeight < 180;
                    final top = choosing
                        ? 0.0
                        : ((c.maxHeight - 180) * .42).clamp(0.0, c.maxHeight);
                    return Stack(
                      children: [
                        AnimatedPositioned(
                          duration: compact ? Duration.zero : duration,
                          curve: Curves.easeInOutCubic,
                          top: top,
                          left: 24,
                          right: 24,
                          child: Column(
                            children: [
                              if (!choosing && !compact) ...[
                                const Icon(
                                  Icons.auto_awesome_rounded,
                                  color: Color(0xffffdbad),
                                  size: 32,
                                ),
                                const SizedBox(height: 12),
                                const FittedBox(
                                  child: Text(
                                    'What should we call you?',
                                    style: TextStyle(
                                      fontSize: 28,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 22),
                              ],
                              if (choosing)
                                FittedBox(
                                  child: Text(
                                    'Hi, ${name.text.trim()}!',
                                    style: const TextStyle(
                                      fontSize: 29,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xfffff1dc),
                                    ),
                                  ),
                                )
                              else
                                TextField(
                                  controller: name,
                                  maxLength: 30,
                                  textAlign: TextAlign.center,
                                  textCapitalization: TextCapitalization.words,
                                  textInputAction: TextInputAction.done,
                                  onSubmitted: (_) => advance(),
                                  onChanged: (_) => setState(() {}),
                                  style: const TextStyle(fontSize: 21),
                                  cursorColor: _blue,
                                  decoration: InputDecoration(
                                    hintText: compact
                                        ? 'What should we call you?'
                                        : 'Your name',
                                    counterText: '',
                                    filled: true,
                                    fillColor: Colors.white10,
                                    border: OutlineInputBorder(
                                      borderSide: BorderSide.none,
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (choosing)
                          Positioned.fill(
                            top: 52,
                            child: TweenAnimationBuilder<double>(
                              duration: duration,
                              tween: Tween(begin: 0, end: 1),
                              builder: (_, t, child) => Opacity(
                                opacity: t * t,
                                child: Transform.translate(
                                  offset: Offset(0, 30 * (1 - t)),
                                  child: child,
                                ),
                              ),
                              child: Column(
                                children: [
                                  const Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    child: FittedBox(
                                      child: Text(
                                        'Choose an avatar for yourself',
                                        style: TextStyle(
                                          fontSize: 18,
                                          color: Colors.white70,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 20),
                                  Expanded(
                                    child: GridView.builder(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 18,
                                        vertical: 6,
                                      ),
                                      gridDelegate:
                                          const SliverGridDelegateWithFixedCrossAxisCount(
                                            crossAxisCount: 4,
                                            mainAxisSpacing: 12,
                                            crossAxisSpacing: 10,
                                          ),
                                      itemCount: options.length,
                                      itemBuilder: (context, i) {
                                        final entry = options[i];
                                        return Semantics(
                                          label: entry.value,
                                          button: true,
                                          selected: selected == entry.key,
                                          child: GestureDetector(
                                            onTap: busy
                                                ? null
                                                : () => setState(
                                                    () => selected = entry.key,
                                                  ),
                                            child: LayoutBuilder(
                                              builder: (_, box) =>
                                                  ClickProfileAvatar(
                                                    avatar: entry.key,
                                                    name: name.text,
                                                    size: box.maxWidth,
                                                    selected:
                                                        selected == entry.key,
                                                  ),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 14),
                child: Column(
                  children: [
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: _blue,
                          foregroundColor: Colors.black,
                        ),
                        onPressed: busy
                            ? null
                            : choosing
                            ? (selected == null ? null : () => finish())
                            : name.text.trim().isEmpty
                            ? null
                            : advance,
                        child: Text(
                          busy
                              ? 'Saving…'
                              : choosing
                              ? 'Save avatar'
                              : 'Continue',
                        ),
                      ),
                    ),
                    if (choosing)
                      TextButton(
                        onPressed: busy ? null : () => finish(skip: true),
                        child: const Text(
                          'Skip for now',
                          style: TextStyle(color: Colors.white70),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
