import '../widgets/zoomable_photo.dart';

import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/clicks_provider.dart';
import '../widgets/save_to_photos_button.dart';

/// NEW: CLICKS: grid of photos taken with Click
class ClicksScreen extends StatefulWidget {
  const ClicksScreen({super.key});

  @override
  State<ClicksScreen> createState() => _ClicksScreenState();
}

class _ClicksScreenState extends State<ClicksScreen> {
  static const blue = Color(0xff00a5eb);
  bool selecting = false, busy = false;
  final selected = <String>{};

  void cancel() => setState(() {
    selecting = false;
    selected.clear();
  });

  Future<void> apply(List<File> files, {required bool deleting}) async {
    if (busy || files.isEmpty) return;
    final provider = context.read<ClicksProvider>();
    if (deleting) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(
            files.length == 1
                ? 'Delete this photo?'
                : 'Delete ${files.length} photos?',
          ),
          content: const Text(
            'This removes the selected photos from Your clicks. Copies in Photos are unaffected.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text(
                'Delete',
                style: TextStyle(color: Colors.redAccent),
              ),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
    }
    setState(() => busy = true);
    final failed = files.map((f) => f.path).toSet();
    try {
      if (deleting) {
        final remaining = await provider.deleteSelected(files);
        failed.retainAll(remaining);
      } else {
        for (final file in files) {
          if (!mounted) return;
          try {
            await provider.exportShot(file);
            failed.remove(file.path);
          } catch (_) {
            continue;
          }
        }
      }
    } catch (_) {
      // Leave unconfirmed items selected for retry.
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
          selected
            ..clear()
            ..addAll(failed);
          selecting = selected.isNotEmpty;
        });
        final count = files.length - failed.length;
        final result = deleting ? 'Deleted $count' : 'Saved $count to Photos';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              failed.isEmpty ? result : '$result. ${failed.length} failed.',
            ),
          ),
        );
      }
    }
  }

  void _open(BuildContext context, int index) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => _ClickViewer(initialIndex: index)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ClicksProvider>();
    final clicks = provider.clicks;

    final chosen = clicks.where((f) => selected.contains(f.path)).toList();
    final all = chosen.length == clicks.length;
    final disabled = busy || chosen.isEmpty;
    return PopScope(
      canPop: !selecting,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && !busy) cancel();
      },
      child: Scaffold(
        backgroundColor: Color(0xFF0F0F0F),
        appBar: AppBar(
          backgroundColor: Color(0xFF0F0F0F),
          foregroundColor: Colors.white,
          //scrolledUnderElevation: 3,// FIX: no colour change while scrolling
          surfaceTintColor: Color.fromARGB(255, 65, 65, 70),
          centerTitle: true,
          leading: selecting
              ? IconButton(
                  tooltip: 'Cancel selection',
                  onPressed: busy ? null : cancel,
                  icon: const Icon(CupertinoIcons.xmark),
                )
              : null,
          title: Text(
            selecting
                ? chosen.isEmpty
                      ? 'Select photos'
                      : '${chosen.length} selected'
                : 'Your clicks',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          actions: [
            if (clicks.isNotEmpty)
              TextButton(
                style: TextButton.styleFrom(foregroundColor: blue),
                onPressed: busy
                    ? null
                    : () => setState(() {
                        if (!selecting) {
                          selecting = true;
                          return;
                        }
                        selected.clear();
                        if (!all) selected.addAll(clicks.map((f) => f.path));
                      }),
                child: Text(
                  !selecting
                      ? 'Select'
                      : all
                      ? 'Deselect all'
                      : 'Select all',
                ),
              ),
          ],
        ),
        bottomNavigationBar: !selecting
            ? null
            : SafeArea(
                top: false,
                minimum: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (busy) const LinearProgressIndicator(color: blue),
                    Row(
                      children: [
                        Expanded(
                          child: TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.white,
                              backgroundColor: const Color(0xff1d1f21),
                            ),
                            onPressed: disabled
                                ? null
                                : () => apply(chosen, deleting: false),
                            icon: const Icon(CupertinoIcons.tray_arrow_down),
                            label: const Text('Save to Photos'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.redAccent,
                              backgroundColor: const Color(0xff1d1f21),
                            ),
                            onPressed: disabled
                                ? null
                                : () => apply(chosen, deleting: true),
                            icon: const Icon(CupertinoIcons.delete),
                            label: const Text('Delete'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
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
                itemBuilder: (context, index) {
                  final path = clicks[index].path;
                  final checked = selected.contains(path);
                  return Semantics(
                    selected: selecting ? checked : null,
                    label: 'Photo ${index + 1}',
                    child: GestureDetector(
                      onTap: busy
                          ? null
                          : () {
                              if (!selecting) {
                                _open(context, index);
                                return;
                              }
                              setState(() {
                                if (!selected.remove(path)) selected.add(path);
                              });
                            },
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.file(
                            clicks[index],
                            fit: BoxFit.cover,
                            cacheWidth: 300, // Small copy = smooth scrolling
                            errorBuilder: (context, error, stack) =>
                                const ColoredBox(
                                  color: Color.fromARGB(255, 32, 31, 31),
                                  child: Icon(
                                    Icons.broken_image_outlined,
                                    color: Colors.white38,
                                  ),
                                ),
                          ),
                          if (selecting)
                            Positioned(
                              right: 7,
                              bottom: 7,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: checked ? blue : Colors.black38,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 1.5,
                                  ),
                                ),
                                child: SizedBox.square(
                                  dimension: 22,
                                  child: checked
                                      ? const Icon(
                                          Icons.check,
                                          size: 16,
                                          color: Colors.white,
                                        )
                                      : null,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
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
          SaveToPhotosButton(
            photo: photo,
            shot: true,
          ), // NEW: saves the current click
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
        itemBuilder: (context, i) => ZoomablePhoto(
          key: ValueKey(clicks[i].path),
          child: Image.file(clicks[i], fit: BoxFit.contain),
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
