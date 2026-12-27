import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'lenses.dart';
import 'viewfinder.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const Click());
}

class Click extends StatelessWidget {
  const Click({super.key, this.discover = availableCameras});
  final Future<List<Lens>> Function() discover;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Click',
    debugShowCheckedModeBanner: false,
    theme: ThemeData.dark().copyWith(scaffoldBackgroundColor: Colors.black),
    home: CameraPage(discover: discover),
  );
}

class CameraPage extends StatefulWidget {
  const CameraPage({required this.discover, super.key});
  final Future<List<Lens>> Function() discover;
  @override
  State<CameraPage> createState() => _CameraPageState();
}

class _CameraPageState extends State<CameraPage> with WidgetsBindingObserver {
  List<Lens> cameras = [];
  CameraController? controller;
  Lens? selected;
  String? error;
  File? pose, shot;
  bool shooting = false;
  Future<void> queue = Future.value();
  int generation = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    open();
    restoreLast();
  }

  Future<void> restoreLast() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      File? latest;
      await for (final file in dir.list()) {
        if (file is File &&
            file.path.startsWith('${dir.path}/click-') &&
            file.path.endsWith('.jpg') &&
            (latest == null || file.path.compareTo(latest.path) > 0)) {
          latest = file;
        }
      }
      if (mounted && shot == null) setState(() => shot = latest);
    } catch (_) {
      /* The camera can still preview without storage. */
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      open();
    } else if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      open(stop: true);
    }
  }

  // Serialize open/close and capture. A permission dialog may suspend the app
  // during initialization, so discard obsolete sessions before showing them.
  void open({Lens? lens, bool stop = false}) {
    final token = ++generation;
    final old = controller;
    setState(() {
      controller = null;
      error = null;
    });
    queue = queue.then((_) async {
      CameraController? next;
      try {
        await old?.dispose();
        if (stop || token != generation) return;
        final found = await widget.discover();
        if (token != generation) return;
        cameras = found;
        final target = lens ?? selected;
        selected = found.contains(target) ? target : preferred(found);
        if (selected == null) {
          setState(() => error = 'No camera detected');
          return;
        }
        next = CameraController(
          selected!,
          ResolutionPreset.max,
          enableAudio: false,
        );
        await next.initialize();
        if (token != generation) return;
        setState(() => controller = next);
        next = null;
      } catch (e) {
        if (token == generation) {
          setState(
            () => error = e is CameraException && e.code.contains('Access')
                ? 'Allow camera access in Settings'
                : 'Could not open camera',
          );
        }
      } finally {
        if (next != null) {
          try {
            await next.dispose();
          } catch (_) {}
        }
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    generation++;
    final old = controller;
    queue.then((_) => old?.dispose());
    super.dispose();
  }

  void message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> pick() async {
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        requestFullMetadata: false,
        maxWidth: 2048,
      );
      if (file != null && mounted) setState(() => pose = File(file.path));
    } catch (_) {
      message('Could not open the reference photo.');
    }
  }

  void capture() {
    final c = controller;
    if (c == null || shooting) return;
    setState(() => shooting = true);
    queue = queue.then((_) async {
      try {
        final photo = await c.takePicture();
        final dir = await getApplicationDocumentsDirectory();
        final saved = File(
          '${dir.path}/click-${DateTime.now().microsecondsSinceEpoch}.jpg',
        );
        await photo.saveTo(saved.path);

        if (mounted) setState(() => shot = saved);
      } catch (_) {
        message('Capture failed. Check camera access and storage.');
      } finally {
        if (mounted) setState(() => shooting = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final other = preferred(
      cameras.where((v) => v.lensDirection != selected?.lensDirection),
    );
    return Viewfinder(
      preview: c == null ? null : CameraPreview(c),
      ratio: c == null ? 0.75 : 1 / c.value.aspectRatio,
      error: error,
      retry: () => open(),
      pose: pose,
      shot: shot,
      pick: pick,
      remove: () => setState(() => pose = null),
      lenses: cameras
          .where((v) => v.lensDirection == selected?.lensDirection)
          .toList(),
      selected: selected,
      change: c == null || shooting ? null : (lens) => open(lens: lens),
      flip: c == null || shooting || other == null
          ? null
          : () => open(lens: other),
      shutter: c == null || shooting ? null : capture,
    );
  }
}
