import 'dart:async'; // Completer, Timer
import 'dart:io';
import 'dart:ui' as ui; // ImageFilter.blur, lerpDouble

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // Clipboard, HapticFeedback
import 'package:gal/gal.dart'; // Save poses to Photos
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../providers/overlay_provider.dart';
import '../providers/saved_poses_provider.dart';
import '../providers/settings_provider.dart';
import '../services/photo_permission.dart';
import '../services/pose_storage.dart';
import '../widgets/liquid_press.dart';
import '../widgets/save_to_photos_button.dart';

const _background = Color(0xFF0F0F0F);
const _pillColor = Color(0xFF1D1F21);
const _selectBlue = Color.fromARGB(255, 0, 165, 235);
const _deleteRed = Color(0xFFFF8B8B);

/// Height of the pill row inside the app bar
const _pillBarHeight = 60.0;

// ---------- NEW: PREVIEW: iPhone-style long-press preview ----------
/// How much a tile grows while you hold it (1.06 = 6% bigger)
const _kLiftScale = 1.06;

/// Tile corner radius (must match _PoseTile)
const _kTileRadius = 7.0;

/// Preview corner radius when fully open
const _kPreviewRadius = 28.0;

/// Spring-like curve: shoots slightly past the target, then settles
const _kPopCurve = Cubic(0.2, 1.25, 0.35, 1.0);

/// The folder of saved poses.
class SavedPosesScreen extends StatefulWidget {
  const SavedPosesScreen({super.key, this.pickMode = false, this.onPoseUsed});

  /// true = opened from the camera's "Add pose" (shows Open Photos)
  final bool pickMode;

  /// Called after "Use photo" (e.g. slide from Profile to the camera)
  final VoidCallback? onPoseUsed;

  @override
  State<SavedPosesScreen> createState() => _SavedPosesScreenState();
}

class _SavedPosesScreenState extends State<SavedPosesScreen> {
  final ImagePicker _picker = ImagePicker();
  bool _busy = false; // Shows a spinner and blocks double taps

  // Selection mode and the selected poses (by file path)
  bool _selecting = false;
  final Set<String> _selected = {};
  final Map<String, GlobalKey> _poseKeys = {};

  // NEW: PREVIEW: real photo sizes (loaded once) and the tile being previewed
  final Map<String, Future<Size?>> _sizeFutures = {};
  String? _previewingPath;

  bool get _isIOS => Theme.of(context).platform == TargetPlatform.iOS;

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  /// Runs a job with the spinner showing
  Future<void> _run(Future<void> Function() job) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await job();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Puts the pose on the camera and goes straight back to it
  void _usePose(File pose) {
    context.read<OverlayProvider>().setReferenceImage(pose);
    final onUsed = widget.onPoseUsed;
    Navigator.of(context).popUntil((route) => route.isFirst);
    onUsed?.call();
  }

  /// "Open Photos": pick one photo and use it right away (not saved)
  Future<void> _openPhotos() => _run(() async {
    if (!await ensurePhotoAccess(context)) return;
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 95, // Also converts HEIC to JPEG
    );
    if (picked == null || !mounted) return;
    _usePose(File(picked.path));
  });

  /// "Add local photos": pick several and copy them into Saved poses
  Future<void> _addLocalPhotos() => _run(() async {
    if (!await ensurePhotoAccess(context)) return;
    final picked = await _picker.pickMultiImage(imageQuality: 95);
    if (picked.isEmpty || !mounted) return;

    final saved = context.read<SavedPosesProvider>();
    final importPaths = <String>[];
    final pendingFiles = <File>[];

    for (final photo in picked) {
      final file = File(photo.path);
      bool isDuplicate;
      try {
        isDuplicate = await saved.containsSameImage(
          file,
          additional: pendingFiles,
        );
      } catch (e) {
        debugPrint('Could not check for duplicate pose: $e');
        _message("Couldn't check whether the photo is already saved");
        return;
      }
      if (!mounted) return;
      if (isDuplicate) {
        const dialogBlue = Color.fromARGB(255, 0, 165, 235);

        final saveDuplicate = await showCupertinoDialog<bool>(
          context: context,
          builder: (dialogContext) => CupertinoAlertDialog(
            title: const Text('Photo already saved'),
            content: const Text(
              'This photo is already in Saved poses. Do you want to save '
              'another copy?',
            ),
            actions: [
              CupertinoDialogAction(
                onPressed: () => Navigator.pop(dialogContext, false),
                textStyle: const TextStyle(color: dialogBlue), // CHANGED
                child: const Text('Cancel'),
              ),
              CupertinoDialogAction(
                isDefaultAction: true, // Keeps it bold
                onPressed: () => Navigator.pop(dialogContext, true),
                textStyle: const TextStyle(color: dialogBlue), // CHANGED
                child: const Text('Save anyway'),
              ),
            ],
          ),
        );
        if (saveDuplicate != true) continue;
      }

      importPaths.add(photo.path);
      pendingFiles.add(file);
    }

    if (importPaths.isEmpty || !mounted) return;
    final added = await saved.importPaths(importPaths);
    _message(added == 1 ? 'Added 1 pose' : 'Added $added poses');
  });

  /// "Add with a link": paste a link and save the photo from it
  Future<void> _addWithLink() async {
    final link = await showDialog<String>(
      context: context,
      builder: (_) => const _LinkDialog(),
    );
    if (link == null || link.isEmpty || !mounted) return;

    await _run(() async {
      try {
        // Read before waiting, so context is still valid
        final saveToLibrary = context
            .read<SettingsProvider>()
            .saveLinkPosesToLibrary;
        final file = await context.read<SavedPosesProvider>().addFromLink(link);

        // Also copy it into the Photos app if the setting is on
        if (saveToLibrary) {
          try {
            await Gal.putImage(file.path);
          } on GalException catch (e) {
            debugPrint('Could not save pose to Photos: ${e.type}');
          }
        }
        _message('Pose saved');
      } on PoseLinkException catch (e) {
        _message(e.message);
      } catch (e) {
        debugPrint('Could not save from link: $e');
        _message("Couldn't save a photo from that link");
      }
    });
  }

  /// Opens the swipe viewer at the tapped pose
  void _openViewer(int index) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _PoseViewer(initialIndex: index, onUse: _usePose),
      ),
    );
  }

  // ======================= NEW: PREVIEW =======================

  /// The photo's real width and height (rotation already applied).
  /// Started as soon as a tile begins to lift, so it's ready in time.
  Future<Size?> _sizeOf(File pose) =>
      _sizeFutures.putIfAbsent(pose.path, () => _loadImageSize(pose));

  Future<Size?> _loadImageSize(File file) {
    final completer = Completer<Size?>();
    final stream = FileImage(file).resolve(ImageConfiguration.empty);
    late final ImageStreamListener listener;

    listener = ImageStreamListener(
      (info, _) {
        if (!completer.isCompleted) {
          completer.complete(
            Size(info.image.width.toDouble(), info.image.height.toDouble()),
          );
        }
        info.dispose();
        stream.removeListener(listener);
      },
      onError: (error, stack) {
        if (!completer.isCompleted) completer.complete(null);
        stream.removeListener(listener);
      },
    );
    stream.addListener(listener);
    return completer.future;
  }

  /// Long press: the photo springs out of its tile with rounded corners
  Future<void> _showPreview(File pose, GlobalKey poseKey) async {
    final box = poseKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;

    // Where the tile is on screen, normal and lifted
    final tileRect = box.localToGlobal(Offset.zero) & box.size;
    final liftedRect = Rect.fromCenter(
      center: tileRect.center,
      width: tileRect.width * _kLiftScale,
      height: tileRect.height * _kLiftScale,
    );

    // Use the photo's real shape, so rounded corners land on the photo
    final imageSize = await _sizeOf(pose);
    if (!mounted) return;

    final screen = MediaQuery.sizeOf(context);
    final safe = MediaQuery.paddingOf(context);
    final maxWidth = screen.width - 32;
    final maxHeight = screen.height - safe.top - safe.bottom - 64;

    final aspect = (imageSize != null && imageSize.height > 0)
        ? imageSize.width / imageSize.height
        : tileRect.width / tileRect.height;

    var width = maxWidth;
    var height = width / aspect;
    if (height > maxHeight) {
      height = maxHeight;
      width = height * aspect;
    }

    final targetRect = Rect.fromCenter(
      center: Offset(
        screen.width / 2,
        safe.top + (screen.height - safe.top - safe.bottom) / 2,
      ),
      width: width,
      height: height,
    );

    HapticFeedback.mediumImpact();
    setState(() => _previewingPath = pose.path); // Hide the tile underneath

    await Navigator.of(context, rootNavigator: true).push<void>(
      PageRouteBuilder<void>(
        opaque: false,
        transitionDuration: const Duration(milliseconds: 420),
        reverseTransitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (_, __, ___) => const SizedBox.expand(),
        transitionsBuilder: (routeContext, animation, _, __) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: _kPopCurve,
            reverseCurve: Curves.easeInOutCubic,
          );

          return AnimatedBuilder(
            animation: curved,
            builder: (context, _) {
              final t = curved.value; // Can go slightly past 1 (overshoot)
              final p = t.clamp(0.0, 1.0);

              // Opening starts from the lifted tile; closing lands on the
              // normal tile, so the photo drops back into place exactly.
              final from = animation.status == AnimationStatus.reverse
                  ? tileRect
                  : liftedRect;
              final rect = Rect.lerp(from, targetRect, t)!;
              final radius = ui.lerpDouble(_kTileRadius, _kPreviewRadius, p)!;

              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.of(routeContext).pop(),
                child: Stack(
                  children: [
                    // Blurred, dimmed background like iOS
                    Positioned.fill(
                      child: BackdropFilter(
                        filter: ui.ImageFilter.blur(
                          sigmaX: 14 * p,
                          sigmaY: 14 * p,
                        ),
                        child: ColoredBox(
                          color: Colors.black.withValues(alpha: 0.55 * p),
                        ),
                      ),
                    ),

                    // The photo with rounded corners and a soft shadow
                    Positioned.fromRect(
                      rect: rect,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(radius),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.45 * p),
                              blurRadius: 30 * p,
                              offset: Offset(0, 12 * p),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(radius),
                          child: Image.file(
                            pose,
                            // cover: fills the box; at the end the box has
                            // the photo's exact shape, so nothing is cropped
                            fit: BoxFit.cover,
                            gaplessPlayback: true,
                            errorBuilder: (context, error, stack) =>
                                const ColoredBox(
                                  color: _pillColor,
                                  child: Icon(
                                    Icons.broken_image_outlined,
                                    color: Colors.white70,
                                    size: 48,
                                  ),
                                ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );

    if (mounted) setState(() => _previewingPath = null); // Show the tile again
  }

  // ======================= SELECT =======================

  void _startSelecting() {
    setState(() {
      _selecting = true;
    });
  }

  void _stopSelecting() {
    setState(() {
      _selecting = false;
      _selected.clear();
    });
  }

  void _toggle(File pose) {
    setState(() {
      if (!_selected.remove(pose.path)) _selected.add(pose.path);
    });
  }

  /// Only the selected paths that still exist in the list
  List<File> _selectedPoses(List<File> poses) => [
    for (final p in poses)
      if (_selected.contains(p.path)) p,
  ];

  /// Download: save every selected pose to Apple Photos
  Future<void> _downloadSelected(List<File> poses) async {
    final chosen = _selectedPoses(poses);
    if (chosen.isEmpty) return;

    await _run(() async {
      var saved = 0;
      for (final pose in chosen) {
        try {
          await Gal.putImage(pose.path);
          saved++;
        } catch (e) {
          debugPrint('Could not save ${pose.path}: $e');
        }
      }

      if (saved == chosen.length) {
        _message(
          saved == 1
              ? 'Saved 1 pose to Photos'
              : 'Saved $saved poses to Photos',
        );
        if (mounted) _stopSelecting();
      } else if (saved == 0) {
        _message('Could not save to Photos. Check Photos access in Settings.');
      } else {
        _message('Saved $saved of ${chosen.length} poses to Photos');
      }
    });
  }

  /// Delete: remove every selected pose after confirming
  Future<void> _deleteSelected(List<File> poses) async {
    final chosen = _selectedPoses(poses);
    if (chosen.isEmpty) return;

    final count = chosen.length;
    final confirmed = await showCupertinoDialog<bool>(
      context: context,
      builder: (dialogContext) => CupertinoAlertDialog(
        title: Text(count == 1 ? 'Delete 1 pose?' : 'Delete $count poses?'),
        content: const Text('They will be removed from Saved poses.'),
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

    // Read providers before any waiting
    final overlay = context.read<OverlayProvider>();
    final saved = context.read<SavedPosesProvider>();

    await _run(() async {
      var deleted = 0;
      for (final pose in chosen) {
        // If this pose is on the camera right now, remove it there too
        if (overlay.referenceImage?.path == pose.path) {
          overlay.clearReferenceImage();
        }
        try {
          await saved.delete(pose);
          deleted++;
        } catch (e) {
          debugPrint('Could not delete ${pose.path}: $e');
        }
      }

      _message(
        deleted == count
            ? (deleted == 1 ? 'Deleted 1 pose' : 'Deleted $deleted poses')
            : 'Deleted $deleted of $count poses',
      );
      if (mounted) _stopSelecting();
    });
  }

  @override
  Widget build(BuildContext context) {
    final saved = context.watch<SavedPosesProvider>();
    final poses = saved.poses;
    final selectedCount = _selectedPoses(poses).length;
    final allSelected = poses.isNotEmpty && selectedCount == poses.length;

    // The back gesture leaves Select mode instead of the page
    return PopScope(
      canPop: !_selecting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selecting) _stopSelecting();
      },
      child: Scaffold(
        backgroundColor: _background,
        appBar: AppBar(
          backgroundColor: _background,
          foregroundColor: Colors.white,
          //scrolledUnderElevation: 0, // No colour change while scrolling
          surfaceTintColor: const Color.fromARGB(255, 65, 65, 70),
          leading: _selecting
              ? IconButton(
                  tooltip: 'Cancel selection',
                  icon: const Icon(CupertinoIcons.xmark),
                  onPressed: _stopSelecting,
                )
              : null,
          title: Text(
            _selecting
                ? (selectedCount == 0
                      ? 'Select poses'
                      : '$selectedCount selected')
                : 'Saved poses',
          ),
          actions: [
            if (_selecting)
              TextButton(
                onPressed: () => setState(() {
                  if (allSelected) {
                    _selected.clear();
                  } else {
                    _selected
                      ..clear()
                      ..addAll(poses.map((p) => p.path));
                  }
                }),
                style: TextButton.styleFrom(foregroundColor: _selectBlue),
                child: Text(allSelected ? 'Deselect all' : 'Select all'),
              )
            else if (poses.isNotEmpty)
              TextButton(
                onPressed: _busy ? null : _startSelecting,
                style: TextButton.styleFrom(foregroundColor: _selectBlue),
                child: const Text('Select'),
              ),
          ],

          // The pill buttons live inside the app bar, under the title.
          // Hidden while selecting.
          bottom: _selecting
              ? null
              : PreferredSize(
                  preferredSize: Size.fromHeight(
                    _pillBarHeight + (widget.pickMode ? 58 : 0),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: _PillButton(
                                icon: Icons.add_photo_alternate_outlined,
                                label: 'Add local photos',
                                onTap: _addLocalPhotos,
                                small: true,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _PillButton(
                                icon: CupertinoIcons.link,
                                label: 'Add with a link',
                                onTap: _addWithLink,
                                small: true,
                              ),
                            ),
                          ],
                        ),
                        if (widget.pickMode) ...[
                          const SizedBox(height: 8),
                          _PillButton(
                            icon: _isIOS
                                ? CupertinoIcons.photo_on_rectangle
                                : Icons.photo_library_outlined,
                            label: _isIOS ? 'Open Photos' : 'Open Gallery',
                            onTap: _openPhotos,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
        ),

        // Download and Delete, only while selecting
        bottomNavigationBar: _selecting
            ? SafeArea(
                top: false,
                minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: _SelectionAction(
                        icon: CupertinoIcons.tray_arrow_down,
                        label: 'Download',
                        color: Colors.white,
                        onTap: selectedCount == 0 || _busy
                            ? null
                            : () => _downloadSelected(poses),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _SelectionAction(
                        icon: CupertinoIcons.delete,
                        label: 'Delete',
                        color: _deleteRed,
                        onTap: selectedCount == 0 || _busy
                            ? null
                            : () => _deleteSelected(poses),
                      ),
                    ),
                  ],
                ),
              )
            : null,

        body: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // The grid
                Expanded(
                  child: saved.isLoading && poses.isEmpty
                      ? const Center(
                          child: CircularProgressIndicator.adaptive(),
                        )
                      : poses.isEmpty
                      ? const _EmptyState()
                      : GridView.builder(
                          padding: const EdgeInsets.fromLTRB(2, 0, 2, 24),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                                mainAxisSpacing: 4,
                                crossAxisSpacing: 4,
                                childAspectRatio: 3 / 4,
                              ),
                          itemCount: poses.length,
                          itemBuilder: (context, index) {
                            final pose = poses[index];
                            final isSelected = _selected.contains(pose.path);
                            final poseKey = _poseKeys.putIfAbsent(
                              pose.path,
                              GlobalKey.new,
                            );

                            return _PoseTile(
                              key: poseKey,
                              pose: pose,
                              selecting: _selecting,
                              selected: isSelected,
                              hidden: _previewingPath == pose.path, // NEW
                              onTap: () => _selecting
                                  ? _toggle(pose)
                                  : _openViewer(index),
                              onDoubleTap: _busy ? null : () => _usePose(pose),
                              // NEW: start loading the photo size early
                              onLiftStart: () => _sizeOf(pose),
                              onLongPress: _busy
                                  ? null
                                  : () => _showPreview(pose, poseKey),
                            );
                          },
                        ),
                ),
              ],
            ),

            // Spinner while picking, importing, downloading or deleting
            if (_busy)
              const Positioned.fill(
                child: ColoredBox(
                  color: Color.fromARGB(180, 15, 15, 15),
                  child: Center(child: CircularProgressIndicator.adaptive()),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// One grid tile, with a tick circle in Select mode.
/// CHANGED: PREVIEW: grows slowly while held, like iOS.
class _PoseTile extends StatefulWidget {
  const _PoseTile({
    super.key,
    required this.pose,
    required this.selecting,
    required this.selected,
    required this.onTap,
    required this.onDoubleTap,
    required this.onLongPress,
    this.onLiftStart,
    this.hidden = false,
  });

  final File pose;
  final bool selecting;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onDoubleTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onLiftStart;
  final bool hidden; // true while this photo is open in the preview

  @override
  State<_PoseTile> createState() => _PoseTileState();
}

class _PoseTileState extends State<_PoseTile>
    with SingleTickerProviderStateMixin {
  late final AnimationController _lift = AnimationController(vsync: this);
  Timer? _liftDelay;

  @override
  void dispose() {
    _liftDelay?.cancel();
    _lift.dispose();
    super.dispose();
  }

  /// Finger down: after a short pause, start growing
  void _startLift() {
    if (widget.onLongPress == null) return;
    _liftDelay?.cancel();
    _liftDelay = Timer(const Duration(milliseconds: 100), () {
      if (!mounted) return;
      widget.onLiftStart?.call();
      _lift.animateTo(
        1,
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOut,
      );
    });
  }

  /// Finger up, scroll, or preview finished: shrink back
  void _dropLift() {
    _liftDelay?.cancel();
    _lift.animateBack(
      0,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: widget.selecting ? widget.selected : null,
      label: 'Saved pose',
      child: GestureDetector(
        onTap: widget.onTap,
        onDoubleTap: widget.onDoubleTap,
        onLongPressDown: (_) => _startLift(),
        onLongPressCancel: _dropLift,
        onLongPress: widget.onLongPress,
        onLongPressUp: _dropLift,
        child: Opacity(
          opacity: widget.hidden ? 0 : 1,
          child: AnimatedBuilder(
            animation: _lift,
            builder: (context, child) => Transform.scale(
              scale: 1 + (_kLiftScale - 1) * _lift.value,
              child: child,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(_kTileRadius),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.file(
                    widget.pose,
                    fit: BoxFit.cover,
                    cacheWidth: 300, // Smooth scrolling
                    errorBuilder: (context, error, stack) => const ColoredBox(
                      color: _pillColor,
                      child: Icon(
                        Icons.broken_image_outlined,
                        color: Colors.white38,
                      ),
                    ),
                  ),
                  if (widget.selected)
                    const ColoredBox(color: Color.fromARGB(90, 0, 0, 0)),
                  if (widget.selecting)
                    Positioned(
                      right: 6,
                      bottom: 6,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: widget.selected ? _selectBlue : Colors.black38,
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                        child: widget.selected
                            ? const Icon(
                                Icons.check,
                                size: 15,
                                color: Colors.white,
                              )
                            : null,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Download / Delete button at the bottom
class _SelectionAction extends StatelessWidget {
  const _SelectionAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap; // null = disabled

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;

    return LiquidPress(
      enabled: enabled,
      stretch: 0.05,
      child: Material(
        color: _pillColor,
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 20, color: enabled ? color : Colors.white24),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: TextStyle(
                    color: enabled ? color : Colors.white24,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Full-screen viewer. Swipe between poses like Photos,
/// pinch or double-tap to zoom, "Use photo" uses the pose on screen.
class _PoseViewer extends StatefulWidget {
  const _PoseViewer({required this.initialIndex, required this.onUse});

  final int initialIndex;
  final ValueChanged<File> onUse;

  @override
  State<_PoseViewer> createState() => _PoseViewerState();
}

class _PoseViewerState extends State<_PoseViewer> {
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

  Future<void> _delete(File pose) async {
    final confirmed = await showCupertinoDialog<bool>(
      context: context,
      builder: (dialogContext) => CupertinoAlertDialog(
        title: const Text('Delete this pose?'),
        content: const Text('It will be removed from Saved poses.'),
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

    final overlay = context.read<OverlayProvider>();
    if (overlay.referenceImage?.path == pose.path) {
      overlay.clearReferenceImage();
    }

    final saved = context.read<SavedPosesProvider>();
    await saved.delete(pose);
    if (!mounted) return;

    final remaining = saved.poses.length;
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
    final poses = context.watch<SavedPosesProvider>().poses;
    if (poses.isEmpty) {
      return const Scaffold(backgroundColor: _background);
    }

    final index = _current.clamp(0, poses.length - 1);
    final pose = poses[index];

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _background,
        foregroundColor: Colors.white,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        title: Text(
          '${index + 1} of ${poses.length}',
          style: const TextStyle(fontSize: 16),
        ),
        actions: [
          SaveToPhotosButton(photo: pose),
          IconButton(
            onPressed: () => _delete(pose),
            icon: const Icon(CupertinoIcons.delete),
            tooltip: 'Delete pose',
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _pageController,
              physics: _zoomed
                  ? const NeverScrollableScrollPhysics()
                  : const BouncingScrollPhysics(),
              itemCount: poses.length,
              onPageChanged: (i) => setState(() {
                _current = i;
                _zoomed = false;
              }),
              itemBuilder: (context, i) => _ZoomablePose(
                key: ValueKey(poses[i].path),
                pose: poses[i],
                onZoomChanged: (zoomed) {
                  if (i == _current && zoomed != _zoomed) {
                    setState(() => _zoomed = zoomed);
                  }
                },
              ),
            ),
          ),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: SizedBox(
              width: double.infinity,
              child: LiquidPress(
                stretch: 0.05,
                child: FilledButton(
                  onPressed: () => widget.onUse(pose),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: const StadiumBorder(),
                    textStyle: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  child: const Text('Use photo'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One page of the viewer. Pinch to zoom, double-tap for 2×.
class _ZoomablePose extends StatefulWidget {
  const _ZoomablePose({
    super.key,
    required this.pose,
    required this.onZoomChanged,
  });

  final File pose;
  final ValueChanged<bool> onZoomChanged;

  @override
  State<_ZoomablePose> createState() => _ZoomablePoseState();
}

class _ZoomablePoseState extends State<_ZoomablePose> {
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
          child: Image.file(widget.pose, fit: BoxFit.contain),
        ),
      ),
    );
  }
}

/// The paste-a-link pop-up. Returns the link, or null if cancelled.
class _LinkDialog extends StatefulWidget {
  const _LinkDialog();

  @override
  State<_LinkDialog> createState() => _LinkDialogState();
}

class _LinkDialogState extends State<_LinkDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (text == null || text.isEmpty) return;
    _controller.text = text;
    _controller.selection = TextSelection.collapsed(offset: text.length);
  }

  void _save() => Navigator.pop(context, _controller.text.trim());

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: _pillColor,
      title: const Text(
        'Add with a link',
        style: TextStyle(color: Colors.white),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Paste a Pinterest Pin or a direct image link.',
            style: TextStyle(color: Colors.white70, fontSize: 13),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            autocorrect: false,
            keyboardType: TextInputType.url,
            style: const TextStyle(color: Colors.white),
            onSubmitted: (_) => _save(),
            decoration: InputDecoration(
              hintText: 'https://…',
              hintStyle: const TextStyle(color: Colors.white38),
              suffixIcon: IconButton(
                onPressed: _paste,
                icon: const Icon(Icons.content_paste, color: Colors.white70),
                tooltip: 'Paste',
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}

/// Dark rounded button with an icon and a label
class _PillButton extends StatelessWidget {
  const _PillButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.small = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool small;

  @override
  Widget build(BuildContext context) {
    return LiquidPress(
      stretch: 0.06,
      child: Material(
        color: _pillColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: InkWell(
          customBorder: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 14,
              vertical: small ? 12 : 10,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: Colors.white, size: small ? 18 : 22),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: small ? 13 : 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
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
            Icon(
              CupertinoIcons.photo_on_rectangle,
              size: 48,
              color: Colors.white38,
            ),
            SizedBox(height: 12),
            Text(
              'No saved poses yet',
              style: TextStyle(color: Colors.white, fontSize: 16),
            ),
            SizedBox(height: 4),
            Text(
              'Add photos from your library or paste a link',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white54, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}
