import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/clicks_provider.dart';
import '../widgets/save_to_photos_button.dart';

/// NEW: CLICKS: grid of photos taken with Click
class ClicksScreen extends StatelessWidget {
  const ClicksScreen({super.key});

  void _open(BuildContext context, int index) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => _ClickViewer(initialIndex: index)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ClicksProvider>();
    final clicks = provider.clicks;

    return Scaffold(
      backgroundColor: Color(0xFF0F0F0F),
      appBar: AppBar(
        backgroundColor: Color(0xFF0F0F0F),
        foregroundColor: Colors.white,
        //scrolledUnderElevation: 3,// FIX: no colour change while scrolling
        surfaceTintColor: Color.fromARGB(255, 65, 65, 70),
        title: const Text('Your clicks'),
      ),
      body: provider.isLoading && clicks.isEmpty
          ? const Center(child: CircularProgressIndicator.adaptive())
          : clicks.isEmpty
          ? const _EmptyState()
          : GridView.builder(
              padding: const EdgeInsets.fromLTRB(2, 0, 2, 24),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 2,
                crossAxisSpacing: 2,
                childAspectRatio: 3 / 4,
              ),
              itemCount: clicks.length,
              itemBuilder: (context, index) => GestureDetector(
                onTap: () => _open(context, index),
                child: Image.file(
                  clicks[index],
                  fit: BoxFit.cover,
                  cacheWidth: 300, // Small copy = smooth scrolling
                  errorBuilder: (context, error, stack) => const ColoredBox(
                    color: Color.fromARGB(255, 32, 31, 31),
                    child: Icon(
                      Icons.broken_image_outlined,
                      color: Colors.white38,
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

/// Full-screen viewer: swipe between clicks, pinch or double-tap to zoom
class _ClickViewer extends StatefulWidget {
  const _ClickViewer({required this.initialIndex});

  final int initialIndex;

  @override
  State<_ClickViewer> createState() => _ClickViewerState();
}

class _ClickViewerState extends State<_ClickViewer> {
  late final PageController _pageController = PageController(
    initialPage: widget.initialIndex,
  );
  late int _current = widget.initialIndex;
  bool _zoomed = false;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _delete(File photo) async {
    final confirmed = await showCupertinoDialog<bool>(
      context: context,
      builder: (dialogContext) => CupertinoAlertDialog(
        title: const Text('Delete this photo?'),
        content: const Text(
          'It will be removed from Your clicks. '
          'A copy saved in Photos is not affected.',
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final provider = context.read<ClicksProvider>();
    await provider.delete(photo);
    if (!mounted) return;

    final remaining = provider.clicks.length;
    if (remaining == 0) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _current = _current.clamp(0, remaining - 1);
      _zoomed = false;
    });
    _pageController.jumpToPage(_current);
  }

  @override
  Widget build(BuildContext context) {
    final clicks = context.watch<ClicksProvider>().clicks;
    if (clicks.isEmpty) return const Scaffold(backgroundColor: Colors.black);

    final index = _current.clamp(0, clicks.length - 1);
    final photo = clicks[index];

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        centerTitle: true,
        title: Text(
          '${index + 1} of ${clicks.length}',
          style: const TextStyle(fontSize: 16),
        ),

        actions: [
          SaveToPhotosButton(photo: photo), // NEW: saves the current click
          IconButton(
            onPressed: () => _delete(photo),
            icon: const Icon(CupertinoIcons.delete),
            tooltip: 'Delete photo',
          ),
          IconButton(
            onPressed: () => _delete(photo),
            icon: const Icon(CupertinoIcons.delete),
            tooltip: 'Delete photo',
          ),
        ],
      ),
      body: PageView.builder(
        controller: _pageController,
        physics: _zoomed
            ? const NeverScrollableScrollPhysics()
            : const BouncingScrollPhysics(),
        itemCount: clicks.length,
        onPageChanged: (i) => setState(() {
          _current = i;
          _zoomed = false;
        }),
        itemBuilder: (context, i) => _ZoomableClick(
          key: ValueKey(clicks[i].path),
          photo: clicks[i],
          onZoomChanged: (zoomed) {
            if (i == _current && zoomed != _zoomed) {
              setState(() => _zoomed = zoomed);
            }
          },
        ),
      ),
    );
  }
}

/// One page of the viewer
class _ZoomableClick extends StatefulWidget {
  const _ZoomableClick({
    super.key,
    required this.photo,
    required this.onZoomChanged,
  });

  final File photo;
  final ValueChanged<bool> onZoomChanged;

  @override
  State<_ZoomableClick> createState() => _ZoomableClickState();
}

class _ZoomableClickState extends State<_ZoomableClick> {
  final TransformationController _transform = TransformationController();
  Offset _doubleTapAt = Offset.zero;
  bool _zoomed = false;

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  void _setZoomed(bool value) {
    if (value == _zoomed) return;
    setState(() => _zoomed = value);
    widget.onZoomChanged(value);
  }

  void _onDoubleTap() {
    if (_zoomed) {
      _transform.value = Matrix4.identity();
      _setZoomed(false);
    } else {
      const scale = 2.0;
      final p = _doubleTapAt;
      _transform.value = Matrix4.identity()
        ..translate(-p.dx * (scale - 1), -p.dy * (scale - 1))
        ..scale(scale);
      _setZoomed(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onDoubleTapDown: (details) => _doubleTapAt = details.localPosition,
      onDoubleTap: _onDoubleTap,
      child: InteractiveViewer(
        transformationController: _transform,
        minScale: 1,
        maxScale: 5,
        panEnabled: _zoomed,
        onInteractionEnd: (_) =>
            _setZoomed(_transform.value.getMaxScaleOnAxis() > 1.01),
        child: SizedBox.expand(
          child: Image.file(widget.photo, fit: BoxFit.contain),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(CupertinoIcons.camera, size: 48, color: Colors.white38),
            SizedBox(height: 12),
            Text(
              'No clicks yet',
              style: TextStyle(color: Colors.white, fontSize: 16),
            ),
            SizedBox(height: 4),
            Text(
              'Photos you take with Click show up here',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white54, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}
