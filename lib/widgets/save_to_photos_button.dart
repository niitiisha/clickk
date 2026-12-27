import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:gal/gal.dart';

class SaveToPhotosButton extends StatefulWidget {
  const SaveToPhotosButton({super.key, required this.photo});

  final File photo;

  @override
  State<SaveToPhotosButton> createState() => _SaveToPhotosButtonState();
}

class _SaveToPhotosButtonState extends State<SaveToPhotosButton> {
  bool _saving = false;

  Future<void> _save() async {
    if (_saving) return;

    // Save the photo that was visible when the button was tapped,
    // even if the user swipes to another photo while saving.
    final photo = widget.photo;
    setState(() => _saving = true);

    try {
      await Gal.putImage(photo.path);
      if (!mounted) return;
      _showMessage('Saved to Photos');
    } catch (error) {
      debugPrint('Could not save photo: $error');
      if (!mounted) return;
      _showMessage('Could not save to Photos. The image is still in Click.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: _saving ? 'Saving to Photos' : 'Save to Photos',
      onPressed: _saving ? null : _save,
      icon: _saving
          ? const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(CupertinoIcons.tray_arrow_down),
    );
  }
}
