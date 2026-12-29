import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../providers/username.dart';

class UsernameField extends StatefulWidget {
  const UsernameField({
    super.key,
    required this.controller,
    required this.decoration,
    required this.check,
    required this.enabled,
    required this.onEdit,
    this.saveError,
  });
  final TextEditingController controller;
  final InputDecoration decoration;
  final Future<bool> Function(String) check;
  final VoidCallback onEdit;
  final bool enabled;
  final String? saveError;
  @override
  State<UsernameField> createState() => _UsernameFieldState();
}

class _UsernameFieldState extends State<UsernameField> {
  Timer? timer;
  int revision = 0;
  String? error;
  bool available = false, checking = false, offline = false;

  void changed(String text) {
    timer?.cancel();
    final version = ++revision;
    widget.onEdit();
    setState(() {
      error = null;
      available = checking = offline = false;
    });
    if (text.isEmpty) return;
    final String name;
    try {
      name = normalizeUsername(text);
    } on FormatException catch (e) {
      setState(() => error = e.message);
      return;
    }
    timer = Timer(const Duration(milliseconds: 350), () async {
      setState(() => checking = true);
      try {
        final ok = await widget.check(name).timeout(const Duration(seconds: 5));
        if (!mounted || version != revision) return;
        setState(() {
          checking = false;
          available = ok;
          if (!ok) error = 'That username is taken.';
        });
      } catch (_) {
        if (mounted && version == revision)
          setState(() {
            checking = false;
            offline = true;
          });
      }
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final message = widget.saveError ?? error;
    final Widget? status = message != null
        ? const Icon(
            Icons.close_rounded,
            color: Colors.redAccent,
            size: 21,
            semanticLabel: 'Username unavailable',
          )
        : available
        ? const Icon(
            Icons.check_rounded,
            color: Colors.greenAccent,
            size: 21,
            semanticLabel: 'Username available',
          )
        : checking
        ? const Center(
            widthFactor: 1,
            heightFactor: 1,
            child: SizedBox.square(
              dimension: 15,
              child: CircularProgressIndicator(
                strokeWidth: 1.6,
                semanticsLabel: 'Checking username',
              ),
            ),
          )
        : null;
    return TextField(
      controller: widget.controller,
      enabled: widget.enabled,
      autocorrect: false,
      enableSuggestions: false,
      textCapitalization: TextCapitalization.none,
      inputFormatters: [
        FilteringTextInputFormatter.deny(RegExp(r'@')),
        TextInputFormatter.withFunction((previous, next) {
          if (!next.composing.isCollapsed) return next;
          return next.copyWith(
            text: next.text.replaceAllMapped(
              RegExp('[A-Z]'),
              (match) => match[0]!.toLowerCase(),
            ),
          );
        }),
      ],
      decoration: widget.decoration.copyWith(
        suffixIcon: status,
        errorText: message,
        helperText: offline
            ? 'Couldn’t check availability. Try again.'
            : '3–20 lowercase letters, numbers or underscores',
        helperMaxLines: 2,
        errorMaxLines: 2,
      ),
      onChanged: changed,
    );
  }
}
