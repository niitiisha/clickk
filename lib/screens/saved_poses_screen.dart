import '../services/pose_upload.dart';
import '../widgets/zoomable_photo.dart';
import 'login_sheet.dart';

import 'dart:async'; // Completer, Timer
import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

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

// iOS can move the documents directory. Store only the unique filename.
String _poseId(File file) => file.uri.pathSegments.last;
List<File> _inFolder(List<File> files, Set<String>? ids) =>
    ids == null ? files : files.where((f) => ids.contains(_poseId(f))).toList();

class SavedPosesScreen extends StatefulWidget {
  const SavedPosesScreen({super.key, this.pickMode = false, this.onPoseUsed})
    : _folder = null,
      _collections = null;
  const SavedPosesScreen._inside(
    this._folder,
    this._collections,
    this.pickMode,
    this.onPoseUsed,
  );
  final String? _folder;
  final Map<String, Set<String>>? _collections;

  /// true = opened from the camera's "Add pose" (shows Open Photos)
  final bool pickMode;

  /// Called after "Use photo" (e.g. slide from Profile to the camera)
  final VoidCallback? onPoseUsed;

  @override
  State<SavedPosesScreen> createState() => _SavedPosesScreenState();
}

class _SavedPosesScreenState extends State<SavedPosesScreen> {
  late final SavedPosesProvider library;
  int seen = 0;
  void refreshFolders() {
    if (seen != library.version) {
      seen = library.version;
      _loadFolders();
    }
  }

  @override
  void dispose() {
    library.removeListener(refreshFolders);
    super.dispose();
  }

  late final String _key;
  late final Map<String, Set<String>> _folders = widget._collections ?? {};
  bool _ready = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    library = context.read<SavedPosesProvider>();
    _key = library.collectionKey;
    if (widget._folder == null) {
      library.addListener(refreshFolders);
      library.sync();
    }
    if (widget._folder == null) {
      _loadFolders();
    } else {
      _ready = true;
    }
  }

  Future<void> _loadFolders() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data =
          jsonDecode(prefs.getString(_key) ?? '{}') as Map<String, dynamic>;
      final result = data.map(
        (name, ids) => MapEntry(name, Set<String>.from(ids as List)),
      );
      if (mounted)
        setState(() {
          _folders
            ..clear()
            ..addAll(result);
          _ready = true;
          _failed = false;
        });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<bool> _saveFolders(Map<String, Set<String>> next) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final ok = await prefs.setString(
        _key,
        jsonEncode(next.map((name, ids) => MapEntry(name, ids.toList()))),
      );
      if (ok) {
        library.sync();
        _folders
          ..clear()
          ..addAll(next);
        if (mounted) setState(() {});
        return true;
      }
    } catch (error) {
      debugPrint('Folder save failed');
    }
    _message('Could not save collection changes.');
    return false;
  }

  bool _collectionsTab = false;
  late String? _current = widget._folder;

  Future<void> _promptLogin(String reason) async {
    try {
      await showLoginOptions(context, reason: reason);
    } catch (_) {
      if (mounted) _message('Could not sign in. Please try again.');
    }
  }

  Future<void> _nameFolder([String? old]) async {
    if (old == null && !library.canCreateCollections) {
      await _promptLogin('Sign in to create collections');
      return;
    }
    final name = await _showEntry(
      context,
      names: _folders.keys.toSet(),
      old: old,
    );
    if (!mounted || name == null || name == old) return;
    await _run(() async {
      final ok = await _saveFolders({
        for (final e in _folders.entries)
          (e.key == old ? name : e.key): e.value,
        if (old == null) name: <String>{},
      });
      if (ok && mounted)
        setState(() {
          if (old == null) {
            _collectionsTab = true;
          } else {
            _current = name;
          }
        });
    });
  }

  Widget _tab(String label, bool collections) {
    final active = _collectionsTab == collections;
    return Semantics(
      selected: active,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _collectionsTab = collections),
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            decoration: BoxDecoration(
              color: active ? const Color(0xff303338) : Colors.transparent,
              border: Border.all(
                color: active ? Colors.transparent : Colors.white24,
              ),
              borderRadius: BorderRadius.circular(30),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: active ? Colors.white : Colors.white70,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _menu(String name, bool hasItems) {
    PopupMenuItem<String> item(String id, IconData icon, String text) {
      final color = id == 'delete' ? _deleteRed : Colors.white;
      return PopupMenuItem(
        value: id,
        enabled: id != 'select' || hasItems,
        child: Row(
          children: [
            Icon(
              icon,
              color: id == 'select' && !hasItems ? Colors.white38 : color,
              size: 21,
            ),
            const SizedBox(width: 14),
            Flexible(
              child: Text(
                text,
                style: TextStyle(
                  color: id == 'select' && !hasItems ? Colors.white38 : color,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return PopupMenuButton<String>(
      tooltip: 'Collection options',
      enabled: !_busy,
      icon: const CircleAvatar(
        backgroundColor: _pillColor,
        child: Icon(Icons.more_horiz, color: Colors.white),
      ),
      color: const Color(0xff1b1d20),
      position: PopupMenuPosition.under,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Colors.white12),
      ),
      onSelected: (v) {
        if (v == 'add') _editPoses(name);
        if (v == 'edit') _nameFolder(name);
        if (v == 'select') _startSelecting();
        if (v == 'delete') _deleteFolder(name);
      },
      itemBuilder: (_) => [
        item('add', CupertinoIcons.plus, 'Add to collection'),
        item('edit', CupertinoIcons.pencil, 'Edit collection'),
        item('select', CupertinoIcons.check_mark_circled, 'Select'),
        item('delete', CupertinoIcons.trash, 'Delete collection'),
      ],
    );
  }

  Future<void> _deleteFolder(String name) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        backgroundColor: _pillColor,
        title: const Text('Delete collection?'),
        content: Text('Remove “$name”? All photos will stay in All.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Delete', style: TextStyle(color: _deleteRed)),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted)
      await _run(() async {
        if (await _saveFolders({..._folders}..remove(name)) && mounted)
          Navigator.pop(context);
      });
  }

  Future<void> _editPoses(String name) async {
    final poses = context.read<SavedPosesProvider>().poses;
    if (poses.isEmpty) {
      _message('Add photos to Saved poses first');
      return;
    }
    final chosen = {..._folders[name]!};
    final apply = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (route) => StatefulBuilder(
          builder: (context, update) => Scaffold(
            backgroundColor: _background,
            appBar: AppBar(
              centerTitle: true,
              backgroundColor: _background,
              title: Text('Saved poses', overflow: TextOverflow.ellipsis),

              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(route, true),
                  child: const Text('Done'),
                ),
              ],
            ),
            body: SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      'Add poses to “$name”',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Expanded(
                    child: GridView.builder(
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            mainAxisSpacing: 3,
                            crossAxisSpacing: 3,
                            childAspectRatio: 0.75,
                          ),
                      itemCount: poses.length,
                      itemBuilder: (context, i) {
                        final file = poses[i];
                        final id = _poseId(file);
                        final selected = chosen.contains(id);
                        return Semantics(
                          selected: selected,
                          button: true,
                          label: 'Pose ${i + 1}',
                          child: GestureDetector(
                            onTap: _folders[name]!.contains(id)
                                ? null
                                : () => update(() {
                                    if (!chosen.add(id)) chosen.remove(id);
                                  }),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                _thumbnail(file),
                                if (selected)
                                  const ColoredBox(color: Color(0x44000000)),
                                Positioned(
                                  right: 6,
                                  top: 6,
                                  child: CircleAvatar(
                                    radius: 13,
                                    backgroundColor: selected
                                        ? _selectBlue
                                        : Colors.black45,
                                    child: Icon(
                                      selected
                                          ? Icons.check
                                          : Icons.circle_outlined,
                                      color: Colors.white,
                                      size: 21,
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
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (apply == true && mounted)
      await _run(() async {
        await _saveFolders({..._folders, name: chosen});
      });
  }

  Future<void> _openFolder(String name) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => SavedPosesScreen._inside(
          name,
          _folders,
          widget.pickMode,
          widget.onPoseUsed,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Widget _thumbnail(File? file) {
    const blank = ColoredBox(color: _pillColor);
    return file == null
        ? blank
        : Image.file(
            file,
            fit: BoxFit.cover,
            cacheWidth: 360,
            errorBuilder: (_, __, ___) => blank,
          );
  }

  Widget _folderGrid(List<File> photos) {
    if (_failed)
      return Center(
        child: TextButton(
          onPressed: _loadFolders,
          child: const Text('Could not load collections. Retry'),
        ),
      );
    if (!_ready)
      return const Center(child: CircularProgressIndicator.adaptive());
    final names = _folders.keys.toList();
    if (names.isEmpty)
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              CupertinoIcons.rectangle_stack,
              size: 48,
              color: Colors.white38,
            ),
            const SizedBox(height: 14),
            const Text(
              'No collections yet',
              style: TextStyle(fontSize: 18, color: Colors.white),
            ),
            TextButton(
              onPressed: () => _nameFolder(),
              child: const Text('Create a collection'),
            ),
          ],
        ),
      );
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          sliver: SliverLayoutBuilder(
            builder: (context, constraints) {
              final side = (constraints.crossAxisExtent - 14) / 2;
              return SliverGrid.builder(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 14,
                  mainAxisExtent:
                      side + 52 + MediaQuery.textScalerOf(context).scale(17),
                ),
                itemCount: names.length,
                itemBuilder: (context, index) {
                  final name = names[index];
                  final items = _inFolder(photos, _folders[name]);
                  return InkWell(
                    onTap: () => _openFolder(name),
                    borderRadius: BorderRadius.circular(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox.square(
                          dimension: side,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Column(
                                  children: [
                                    for (var row = 0; row < 2; row++) ...[
                                      if (row > 0) const SizedBox(height: 2),
                                      Expanded(
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            for (
                                              var col = 0;
                                              col < 2;
                                              col++
                                            ) ...[
                                              if (col > 0)
                                                const SizedBox(width: 2),
                                              Expanded(
                                                child: _thumbnail(
                                                  items.elementAtOrNull(
                                                    2 * row + col,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                if (items.isEmpty)
                                  const Center(
                                    child: Icon(
                                      CupertinoIcons.folder,
                                      size: 36,
                                      color: Colors.white38,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        Expanded(
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 17,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      '${items.length}',
                                      maxLines: 1,
                                      style: const TextStyle(
                                        color: Colors.white54,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),

        const SliverSafeArea(
          top: false,
          sliver: SliverToBoxAdapter(child: SizedBox(height: 20)),
        ),
      ],
    );
  }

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
    if (library.canImportLinks && library.full) {
      _message(poseLimitMessage);
      return;
    }
    if (!library.canImportLinks &&
        library.poses.length >= SavedPosesProvider.guestLimit) {
      await _promptLogin('Guests can save 6 poses. Sign in for more.');
      return;
    }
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
        debugPrint('Could not check for duplicate pose');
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
    if (!mounted) return;
    if (saved.canImportLinks && saved.full && added < importPaths.length) {
      _message("Added $added of ${importPaths.length}. $poseLimitMessage");
      return;
    }
    if (!saved.canImportLinks &&
        added < importPaths.length &&
        saved.poses.length >= SavedPosesProvider.guestLimit) {
      await _promptLogin(
        'Added $added of ${importPaths.length}. Guests can save 6 poses. Sign in for more.',
      );
      return;
    }

    _message(added == 1 ? 'Added 1 pose' : 'Added $added poses');
  });

  /// "Add with a link": paste a link and save the photo from it
  Future<void> _addWithLink() async {
    if (!context.read<SavedPosesProvider>().canImportLinks) {
      try {
        await showLoginOptions(context, forLink: true);
      } catch (_) {
        if (mounted) _message('Could not open sign-in. Try again.');
      }
      return;
    }
    if (library.full) {
      _message(poseLimitMessage);
      return;
    }
    final link = await _showEntry(context);
    if (link == null || link.isEmpty || !mounted) return;

    await _run(() async {
      try {
        // Read before waiting, so context is still valid
        final settings = context.read<SettingsProvider>();
        final file = await context.read<SavedPosesProvider>().addFromLink(link);
        if (!mounted) return;
        await settings.load();
        if (!mounted) return;

        // Also copy it into the Photos app if the setting is on
        if (settings.saveLinkPosesToLibrary) {
          try {
            await Gal.putImage(file.path);
          } on GalException catch (e) {
            debugPrint('Could not save pose to Photos: ${e.type}');
            _message('Pose saved in Click, but not copied to Photos');
            return;
          }
        }
        _message('Pose saved');
      } on PoseLimitReached {
        _message(poseLimitMessage);
      } on PoseLinkException catch (e) {
        _message(e.message);
      } catch (e) {
        debugPrint('Could not save from link');
        _message("Couldn't save a photo from that link");
      }
    });
  }

  /// Opens the swipe viewer at the tapped pose
  void _openViewer(int index) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _PoseViewer(
          ids: _folders[_current],
          initialIndex: index,
          onUse: _usePose,
        ),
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
          debugPrint('Could not save');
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
          debugPrint('Could not delete');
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
    final folder = _current;
    if (folder != null && !_folders.containsKey(folder))
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Collection no longer available')),
      );
    final poses = _inFolder(saved.poses, _folders[folder]);
    final selectedCount = _selectedPoses(poses).length;
    final allSelected = poses.isNotEmpty && selectedCount == poses.length;

    // The back gesture leaves Select mode instead of the page
    return TweenAnimationBuilder<double>(
      tween: Tween(end: _collectionsTab ? 1.0 : 0.0),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 320),
      curve: Curves.easeInOutCubic,
      builder: (context, t, child) {
        final importsHeight =
            (_pillBarHeight - 8 + (widget.pickMode ? 58 : 0)) * (1 - t);
        return PopScope(
          canPop: !_selecting,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && _selecting) _stopSelecting();
          },
          child: Scaffold(
            backgroundColor: _background,
            appBar: AppBar(
              centerTitle: true,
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
                    : folder ?? 'Saved poses',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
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
                else if (folder != null)
                  _menu(folder, poses.isNotEmpty)
                else ...[
                  if (!_collectionsTab && poses.isNotEmpty)
                    TextButton(
                      onPressed: _busy ? null : _startSelecting,
                      child: const Text('Select'),
                    ),
                  if (_collectionsTab)
                    IconButton(
                      tooltip: 'New collection',
                      onPressed: _ready && !_busy ? () => _nameFolder() : null,
                      icon: const CircleAvatar(
                        radius: 18,
                        backgroundColor: _pillColor,
                        child: Icon(
                          CupertinoIcons.plus,
                          color: Colors.white,
                          size: 21,
                        ),
                      ),
                    ),
                ],
              ],

              // The pill buttons live inside the app bar, under the title.
              // Hidden while selecting.
              bottom: _selecting
                  ? null
                  : folder != null
                  ? PreferredSize(
                      preferredSize: const Size.fromHeight(34),
                      child: Container(
                        alignment: Alignment.centerLeft,
                        height: 34,
                        padding: const EdgeInsets.only(left: 16, bottom: 10),
                        child: Text(
                          poses.length == 1
                              ? '1 saved pose'
                              : '${poses.length} saved poses',
                          style: const TextStyle(color: Colors.white60),
                        ),
                      ),
                    )
                  : PreferredSize(
                      preferredSize: Size.fromHeight(64 + importsHeight),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                        child: Column(
                          children: [
                            if (t < 1)
                              SizedBox(
                                height: importsHeight,
                                child: ClipRect(
                                  child: OverflowBox(
                                    alignment: Alignment.topCenter,
                                    minHeight: 0,
                                    maxHeight: double.infinity,
                                    child: IgnorePointer(
                                      ignoring: _collectionsTab,
                                      child: Opacity(
                                        opacity: (1 - 2 * t).clamp(0.0, 1.0),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: _PillButton(
                                                    icon: Icons
                                                        .add_photo_alternate_outlined,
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
                                                    ? CupertinoIcons
                                                          .photo_on_rectangle
                                                    : Icons
                                                          .photo_library_outlined,
                                                label: _isIOS
                                                    ? 'Open Photos'
                                                    : 'Open Gallery',
                                                onTap: _openPhotos,
                                              ),
                                            ],
                                            const SizedBox(height: 8),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            SizedBox(
                              height: 48,
                              child: Row(
                                children: [
                                  _tab('All', false),
                                  const SizedBox(width: 8),
                                  _tab('Collections', true),
                                ],
                              ),
                            ),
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
                            label: folder == null ? 'Delete' : 'Remove',
                            color: _deleteRed,
                            onTap: selectedCount == 0 || _busy
                                ? null
                                : folder == null
                                ? () => _deleteSelected(poses)
                                : () => _run(() async {
                                    final keep = {..._folders[folder]!}
                                      ..removeAll(
                                        _selectedPoses(poses).map(_poseId),
                                      );
                                    if (await _saveFolders({
                                          ..._folders,
                                          folder: keep,
                                        }) &&
                                        mounted)
                                      _stopSelecting();
                                  }),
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
                    if (saved.failed)
                      TextButton.icon(
                        onPressed: saved.sync,
                        icon: const Icon(Icons.sync_problem),
                        label: Text(
                          saved.quotaConflict
                              ? poseLimitMessage
                              : 'Sync paused · Retry',
                        ),
                      ),
                    // The grid
                    Expanded(
                      child: saved.isLoading && poses.isEmpty
                          ? const Center(
                              child: CircularProgressIndicator.adaptive(),
                            )
                          : folder == null && _collectionsTab
                          ? _folderGrid(poses)
                          : poses.isEmpty && folder != null
                          ? const Center(
                              child: Text(
                                'Use ••• to add poses to this collection',
                                style: TextStyle(color: Colors.white60),
                              ),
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
                                final isSelected = _selected.contains(
                                  pose.path,
                                );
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
                                  onDoubleTap: _busy
                                      ? null
                                      : () => _usePose(pose),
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
                      child: Center(
                        child: CircularProgressIndicator.adaptive(),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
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
  const _PoseViewer({
    required this.ids,
    required this.initialIndex,
    required this.onUse,
  });

  final Set<String>? ids;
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

    final remaining = _inFolder(saved.poses, widget.ids).length;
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
    final poses = _inFolder(
      context.watch<SavedPosesProvider>().poses,
      widget.ids,
    );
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
              itemBuilder: (context, i) => ZoomablePhoto(
                key: ValueKey(poses[i].path),
                child: Image.file(poses[i], fit: BoxFit.contain),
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

Future<String?> _showEntry(
  BuildContext context, {
  Set<String>? names,
  String? old,
}) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: const Color(0xff191b1e),
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
  ),
  builder: (_) => _EntrySheet(names, old),
);

class _EntrySheet extends StatefulWidget {
  const _EntrySheet(this.names, this.old);
  final Set<String>? names;
  final String? old;
  @override
  State<_EntrySheet> createState() => _EntrySheetState();
}

class _EntrySheetState extends State<_EntrySheet> {
  late final _text = TextEditingController(text: widget.old);
  String? error;
  bool get link => widget.names == null;
  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void submit() {
    final v = link ? PoseStorage.extractLink(_text.text) : _text.text.trim();
    if (v.isEmpty) return;
    if (link) {
      final url = Uri.tryParse(v);
      if (url == null ||
          !['http', 'https'].contains(url.scheme) ||
          url.host.isEmpty) {
        setState(() => error = 'Enter a full link starting with https://');
        return;
      }
    } else if (v.toLowerCase() == 'all' ||
        widget.names!.any(
          (n) => n != widget.old && n.toLowerCase() == v.toLowerCase(),
        )) {
      setState(() => error = 'Choose a different collection name');
      return;
    }
    Navigator.pop(context, v);
  }

  @override
  Widget build(BuildContext context) {
    final title = link
        ? 'Add with a link'
        : widget.old == null
        ? 'New collection'
        : 'Edit collection';
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 10, 22, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  if (link) ...[
                    const CircleAvatar(
                      backgroundColor: Color(0xff153749),
                      child: Icon(CupertinoIcons.link, color: _selectBlue),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(
                      CupertinoIcons.xmark_circle_fill,
                      color: Colors.white54,
                    ),
                  ),
                ],
              ),
              if (!link)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 18),
                  child: Center(
                    child: Icon(
                      CupertinoIcons.rectangle_stack_badge_plus,
                      size: 58,
                      color: _selectBlue,
                    ),
                  ),
                )
              else
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'Paste a Pinterest Pin or a direct image link.',
                    style: TextStyle(color: Colors.white70),
                  ),
                ),
              TextField(
                controller: _text,
                autofocus: true,
                autocorrect: false,
                maxLength: link ? null : 40,
                keyboardType: link ? TextInputType.url : TextInputType.text,
                textCapitalization: link
                    ? TextCapitalization.none
                    : TextCapitalization.sentences,
                onChanged: (_) => setState(() => error = null),
                onSubmitted: (_) => submit(),
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: _background,
                  errorText: error,
                  hintText: link ? 'https://…' : 'Collection name',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                  suffixIcon: link
                      ? TextButton(
                          onPressed: () async {
                            final value = (await Clipboard.getData(
                              Clipboard.kTextPlain,
                            ))?.text?.trim();
                            if (mounted && value != null)
                              setState(() {
                                _text.text = value;
                                error = null;
                              });
                          },
                          child: const Text('Paste'),
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _selectBlue,
                  foregroundColor: Colors.black,
                  minimumSize: const Size(0, 50),
                ),
                onPressed: _text.text.trim().isEmpty ? null : submit,
                child: Text(
                  link
                      ? 'Save pose'
                      : widget.old == null
                      ? 'Create'
                      : 'Save',
                ),
              ),
            ],
          ),
        ),
      ),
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
