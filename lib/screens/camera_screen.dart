import '../services/photo_storage.dart';

import 'dart:math' as math;
import 'dart:async'; // StreamSubscription
import 'dart:io'; // File, Platform

import 'package:camera/camera.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../providers/overlay_provider.dart';
import '../services/device_tilt.dart';
import '../services/lens.dart';
import '../services/ios_zoom.dart';
import '../services/photo_cropper.dart';
import '../services/pinch_bus.dart'; // CHANGED: PINCH FIX
import '../widgets/camera_settings_panel.dart';
import '../widgets/zoom_controls.dart';
import '../widgets/liquid_press.dart';
import 'saved_poses_screen.dart'; // NEW: SAVED POSES
import '../providers/settings_provider.dart'; // NEW: SETTINGS

import '../providers/clicks_provider.dart'; // NEW: CLICKS
import 'clicks_screen.dart'; // NEW: CLICKS
import '../services/focus_mapping.dart'; // NEW: FOCUS
import '../widgets/shutter_blink.dart';
import '../widgets/focus_indicator.dart'; // NEW: FOCUS

/// The main screen: camera frame + reference overlay + controls.
class CameraScreen extends StatefulWidget {
  const CameraScreen({
    super.key,
    this.pinch, // CHANGED: PINCH FIX
  });

  /// CHANGED: PINCH FIX: pinch info sent from the home screen
  final PinchBus? pinch;

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen>
    with WidgetsBindingObserver, AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  // ---------- Cameras ----------
  final Map<Lens, CameraDescription> _backCameras = {};
  CameraDescription? _frontCamera;
  bool _usingFront = false;
  Lens _lens = Lens.wide;

  String _modelId = '';
  CameraProfile _backProfile = kUnknownProfile;
  CameraDescription? _combinedRear;
  IOSZoom? _rearZoom, _frontZoom;
  IOSZoom? get _nativeZoom => _usingFront ? _frontZoom : _rearZoom;

  CameraController? _controller;
  bool _isLoading = true;
  bool _cameraStartFailed = false;
  static final bool _isSimulator =
      Platform.isIOS &&
      (Platform.environment['SIMULATOR_MODEL_IDENTIFIER']?.isNotEmpty ?? false);

  bool get _namedLenses =>
      !_usingFront &&
      _combinedRear == null &&
      _backProfile.name == kUnknownProfile.name &&
      _backCameras.length > 1;

  // ---------- Zoom ----------
  double _zoom = 1.0;
  double _controllerMinZoom = 1.0;
  double _controllerMaxZoom = 1.0;
  double _pinchStartZoom = 1.0;
  bool _pinchRunning = false; // CHANGED: PINCH FIX

  final ImagePicker _picker = ImagePicker();
  bool _isPicking = false;

  // ---------- Camera settings ----------
  FlashMode _flashMode = FlashMode.off;
  bool _changingFlash = false;
  int _timerSeconds = 0;
  double _exposure = 0.0;
  double _minExposure = -2.0;
  double _maxExposure = 2.0;
  bool _menuOpen = false;
  bool _showExposureSlider = false;
  bool _showGrid = false; // NEW: GRID: off when Click starts.
  // ---------- NEW: FOCUS ----------
  Offset? _focusPoint; // Box centre in frame pixels (null = hidden)
  bool _aeAfLocked = false;
  bool _focusDimmed = false;
  bool _exposureDragging = false;
  int _focusSerial = 0; // Replays the box animation on each tap
  Timer? _focusTimer;
  double _dragExposureStart = 0;
  double _exposureDragDy = 0;

  // ---------- Taking photos ----------
  File? _lastPhoto;
  bool _isCapturing = false;
  int _shutterSerial = 0;
  Future<void> _metering = Future.value();
  Future<void> _biasUpdate = Future.value();
  int _biasSerial = 0;
  int? _countdown;

  // ---------- How the phone is being held ----------
  DeviceTilt _tilt = DeviceTilt.portrait;
  StreamSubscription<AccelerometerEvent>? _tiltSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.pinch?.addListener(_onPinch); // CHANGED: PINCH FIX
    _setupCameras();
    _listenToTilt();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.pinch?.removeListener(_onPinch); // CHANGED: PINCH FIX
    _tiltSubscription?.cancel();
    _controller?.dispose();
    _focusTimer?.cancel(); // NEW: FOCUS
    super.dispose();
  }

  // ======================= CHANGED: PINCH FIX =======================

  /// Runs every time the pinch bus changes
  void _onPinch() {
    final p = widget.pinch;
    if (p == null) return;

    if (!p.active) {
      _pinchRunning = false; // Fingers lifted
      return;
    }
    if (!_pinchRunning) {
      _pinchRunning = true;
      _pinchStartZoom = _zoom; // Remember zoom when the pinch began
    }
    _setZoom(_pinchStartZoom * p.scale);
  }

  // ======================= Helpers =======================

  bool get _hasCameras => _frontCamera != null || _backCameras.isNotEmpty;
  bool get _demoMode => !_hasCameras;
  bool get _canFlip => _frontCamera != null && _backCameras.isNotEmpty;

  CameraProfile get _profile =>
      _nativeZoom?.profile ?? (_usingFront ? kFrontProfile : _backProfile);

  double get _minZoom => _profile.minZoom;
  double get _maxZoom => _profile.maxZoom;

  CameraDescription? get _activeCamera {
    if (_usingFront) return _frontCamera;
    return _combinedRear ??
        _backCameras[_lens] ??
        _backCameras[Lens.wide] ??
        (_backCameras.isEmpty ? null : _backCameras.values.first);
  }

  double _controllerZoom() {
    final native = _nativeZoom;
    if (native != null) {
      return native
          .sensorZoom(_zoom)
          .clamp(_controllerMinZoom, _controllerMaxZoom);
    }
    final factor = _profile.lensFactor(_lens);
    return (_zoom / factor)
        .clamp(_controllerMinZoom, _controllerMaxZoom)
        .toDouble();
  }

  Future<String> _readModelId() async {
    if (!Platform.isIOS) return 'unknown';
    final simulatorModel = Platform.environment['SIMULATOR_MODEL_IDENTIFIER'];
    if (simulatorModel != null && simulatorModel.isNotEmpty) {
      return simulatorModel;
    }
    try {
      final info = await DeviceInfoPlugin().iosInfo;
      return info.utsname.machine;
    } catch (e) {
      debugPrint('Could not read model');
      return 'unknown';
    }
  }

  // ======================= Tilt =======================

  void _listenToTilt() {
    _tiltSubscription =
        accelerometerEventStream(samplingPeriod: SensorInterval.uiInterval)
            .listen((event) {
              final next = tiltFromAccelerometer(event.x, event.y, _tilt);
              if (next != _tilt && mounted) setState(() => _tilt = next);
            }, onError: (Object e) => debugPrint('No accelerometer'));
  }

  // ======================= CAMERA =======================

  Future<void> _setupCameras() async {
    _modelId = await _readModelId();
    final modelProfile = profileForModel(_modelId);

    List<CameraDescription> cameras = [];
    try {
      cameras = await availableCameras();
    } on CameraException catch (e) {
      debugPrint('Could not list cameras: ${e.code}');
    }

    for (final camera in cameras) {
      if (camera.lensDirection == CameraLensDirection.front) {
        _frontCamera ??= camera;
        continue;
      }
      if (camera.lensDirection != CameraLensDirection.back) continue;

      final lens = switch (camera.lensType) {
        CameraLensType.ultraWide => Lens.ultraWide,
        CameraLensType.telephoto => Lens.telephoto,
        _ => Lens.wide,
      };
      _backCameras.putIfAbsent(lens, () => camera);
    }

    if (!_hasCameras) {
      if (!mounted) return;
      setState(() {
        _cameraStartFailed = !_isSimulator;
        // Explicit preview fixture for inspecting the dial without hardware.
        _backProfile = const bool.fromEnvironment('CLICK_LENS_DEMO')
            ? CameraProfile(
                name: 'Sample lenses',
                stops: kLatestProProfile.stops,
                maxZoom: kLatestProProfile.maxZoom,
              )
            : modelProfile;
        _isLoading = false;
      });
      return;
    }

    _backProfile = _backCameras.isEmpty
        ? modelProfile
        : modelProfile.onlyWith(_backCameras.keys.toSet());

    if (Platform.isIOS && _backCameras.isNotEmpty) {
      _combinedRear = await IOSZoom.combined(_backCameras.values.first);
    }
    if (!mounted) return;
    if (_backCameras.isEmpty) _usingFront = true;
    _lens = _profile.lenses.contains(Lens.wide)
        ? Lens.wide
        : _profile.stops.first.lens;
    _zoom = _usingFront || _combinedRear != null
        ? 1.0
        : _profile.lensFactor(_lens);

    await _startCamera(_activeCamera!);
  }

  Future<void> _startCamera(CameraDescription camera) async {
    if (!mounted) return;
    final oldController = _controller;

    setState(() {
      _controller = null;
      _cameraStartFailed = false;
      _isLoading = true;
    });
    await oldController?.dispose();

    final newController = CameraController(
      camera,
      ResolutionPreset.max,
      enableAudio: false,
    );

    try {
      await newController.initialize();
    } on CameraException catch (e) {
      debugPrint('Camera failed to start: ${e.code}');
      await newController.dispose();
      if (!mounted) return;
      if (camera == _combinedRear && !e.code.contains('Access')) {
        await _usePhysicalCamera();
        return;
      }
      setState(() {
        _cameraStartFailed = true;
        _isLoading = false;
      });
      return;
    }

    try {
      await newController.lockCaptureOrientation(DeviceOrientation.portraitUp);
    } on CameraException catch (e) {
      debugPrint('Could not lock orientation: ${e.code}');
    }

    try {
      _minExposure = await newController.getMinExposureOffset();
      _maxExposure = await newController.getMaxExposureOffset();
      if (_maxExposure > _minExposure) {
        _exposure = _exposure.clamp(_minExposure, _maxExposure).toDouble();
        await newController.setExposureOffset(_exposure);
      }
    } on CameraException catch (e) {
      debugPrint('Could not apply camera settings: ${e.code}');
    }

    // Flash should still be applied if exposure configuration failed.
    var appliedFlash = _flashMode;
    try {
      await newController.setFlashMode(appliedFlash);
    } on CameraException catch (e) {
      debugPrint('Could not restore flash: ${e.code}');
      appliedFlash = FlashMode.off;
      if (_flashMode != FlashMode.off) {
        try {
          await newController.setFlashMode(FlashMode.off);
        } on CameraException catch (_) {
          // Cameras without a flash may reject even the off setting.
        }
      }
    }

    _controllerMinZoom = _controllerMaxZoom = 1;
    if (_usingFront) {
      _frontZoom = null;
    } else {
      _rearZoom = null;
    }
    try {
      _controllerMinZoom = await newController.getMinZoomLevel();
      _controllerMaxZoom = await newController.getMaxZoomLevel();
      if (Platform.isIOS &&
          (_usingFront ||
              camera == _combinedRear ||
              _backCameras.length == 1)) {
        final scale = await IOSZoom.read(
          camera.name,
          _controllerMinZoom,
          _controllerMaxZoom,
        );
        if (_usingFront) {
          _frontZoom = scale;
        } else {
          _rearZoom = scale;
        }
      }
    } on CameraException catch (e) {
      debugPrint('Could not read zoom limits: ${e.code}');
    }
    if (camera == _combinedRear && (_rearZoom?.profile.stops.length ?? 0) < 2) {
      await newController.dispose();
      await _usePhysicalCamera();
      return;
    }
    if (_nativeZoom == null &&
        !_usingFront &&
        _backProfile.name == kUnknownProfile.name) {
      _backProfile = CameraProfile(
        name: kUnknownProfile.name,
        stops: [ZoomStop(1, _lens)],
        maxZoom: _controllerMaxZoom < 1 ? 1 : _controllerMaxZoom,
      );
    }
    if (_nativeZoom != null) _lens = Lens.wide;
    _zoom = _zoom.clamp(_minZoom, _maxZoom);
    try {
      await newController.setZoomLevel(_controllerZoom());
    } on CameraException catch (e) {
      debugPrint('Could not set zoom: ${e.code}');
    }

    if (!mounted) {
      await newController.dispose();
      return;
    }

    _focusTimer?.cancel(); // NEW: FOCUS
    setState(() {
      _controller = newController;
      _flashMode = appliedFlash;
      _isLoading = false;
      // NEW: FOCUS: a new camera starts unlocked, so clear the UI to match
      _aeAfLocked = false;
      _focusPoint = null;
      _exposureDragging = false;
    });

    if (!_usingFront) {
      final wanted = lensForZoom(_zoom, _profile);
      if (wanted != _lens) {
        _lens = wanted;
        await _startCamera(_activeCamera!);
      }
    }
  }

  Future<void> _usePhysicalCamera() async {
    _combinedRear = null;
    _rearZoom = null;
    _lens = _backCameras.containsKey(Lens.wide)
        ? Lens.wide
        : _backCameras.keys.first;
    _zoom = _backProfile.lensFactor(_lens);
    if (mounted) await _startCamera(_activeCamera!);
  }

  Future<void> _setZoom(double value) async {
    if (_isLoading && _namedLenses) return;
    final target = value.clamp(_minZoom, _maxZoom).toDouble();
    final wantedLens = _usingFront ? _lens : lensForZoom(target, _profile);

    setState(() => _zoom = target);

    if (_demoMode) {
      setState(() => _lens = wantedLens);
      return;
    }

    if (wantedLens != _lens) {
      if (_isLoading) return;
      _lens = wantedLens;
      await _startCamera(_activeCamera!);
      return;
    }

    final c = _readyController;
    if (c == null) return;
    try {
      await c.setZoomLevel(_controllerZoom());
    } on CameraException catch (e) {
      debugPrint('Could not set zoom: ${e.code}');
    }
  }

  Future<void> _flipCamera() async {
    if (!_canFlip || _isLoading) return;

    _usingFront = !_usingFront;
    _lens = _backProfile.lenses.contains(Lens.wide)
        ? Lens.wide
        : _backProfile.stops.first.lens;
    _zoom = _usingFront || _combinedRear != null
        ? 1.0
        : _backProfile.lensFactor(_lens);

    await _startCamera(_activeCamera!);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_hasCameras) return;

    if (state == AppLifecycleState.inactive) {
      final controller = _controller;
      if (controller == null) return;
      setState(() => _controller = null);
      controller.dispose();
    } else if (state == AppLifecycleState.resumed &&
        _controller == null &&
        !_isLoading) {
      final camera = _activeCamera;
      if (camera != null) _startCamera(camera);
    }
  }

  CameraController? get _readyController {
    final c = _controller;
    return (c != null && c.value.isInitialized) ? c : null;
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }
  // ======================= NEW: FOCUS =======================

  /// Tap position in the frame → camera's 0–1 point (null on the Simulator)
  Offset? _cameraPointFor(Offset tap, Size frame) {
    final preview = _readyController?.value.previewSize;
    if (preview == null) return null;
    return framePointToCameraPoint(
      tap: tap,
      frame: frame,
      // previewSize is landscape; the preview is drawn portrait
      preview: Size(preview.height, preview.width),
    );
  }

  /// Unlocked: hide the box after a moment. Locked: just dim it.
  void _restartFocusTimer() {
    _focusTimer?.cancel();
    _focusTimer = Timer(const Duration(milliseconds: 2500), () {
      if (!mounted) return;
      setState(() {
        if (_aeAfLocked) {
          _focusDimmed = true;
        } else {
          _focusPoint = null;
        }
      });
    });
  }

  void _targetPoint(Offset tap, Size frame, {bool lock = false}) {
    if (lock) HapticFeedback.mediumImpact();
    final serial = ++_focusSerial;
    _biasSerial++;
    setState(() {
      _focusPoint = tap;
      _focusDimmed = false;
      _aeAfLocked = lock;
      _exposure = 0;
    });
    _restartFocusTimer();
    final c = _readyController;
    final point = _cameraPointFor(tap, frame);
    if (c == null || point == null) return;

    bool current() => mounted && c == _controller && serial == _focusSerial;
    Future<void> apply(Future<void> Function() action) async {
      if (!current()) return;
      try {
        await action();
      } on CameraException catch (e) {
        debugPrint('Camera metering: ${e.code}');
      }
    }

    // Release any previous lock before metering the new point. Keep the
    // exposure and focus operations independent on fixed-focus lenses.
    _metering = _biasUpdate.then((_) async {
      await apply(() => c.setExposureMode(ExposureMode.auto));
      if (_maxExposure > _minExposure) {
        await apply(() async {
          await c.setExposureOffset(0);
        });
      }
      if (current() && c.value.exposurePointSupported) {
        await apply(() => c.setExposurePoint(point));
      }
      await apply(() => c.setFocusMode(FocusMode.auto));
      if (current() && c.value.focusPointSupported) {
        await apply(() => c.setFocusPoint(point));
      }
      if (lock) {
        await apply(() => c.setFocusMode(FocusMode.locked));
        await apply(() => c.setExposureMode(ExposureMode.locked));
      }
    });
    _biasUpdate = _metering;
  }

  void _onExposureDragStart(DragStartDetails details) {
    // Leave two-finger gestures to pinch zoom
    if (_focusPoint == null || (widget.pinch?.active ?? false)) return;
    _focusTimer?.cancel();
    _dragExposureStart = _exposure;
    _exposureDragDy = 0;
    setState(() {
      _exposureDragging = true;
      _focusDimmed = false;
    });
  }

  void _onExposureDragUpdate(DragUpdateDetails details) {
    if (!_exposureDragging) return;
    if (widget.pinch?.active ?? false) {
      _onExposureDragEnd(); // A second finger arrived: stop adjusting
      return;
    }

    _exposureDragDy += details.delta.dy;
    if (_maxExposure <= _minExposure) return;

    // Drag up (negative dy) = brighter
    final value =
        (_dragExposureStart - _exposureDragDy / kExposureDragPixelsPerEv)
            .clamp(_minExposure, _maxExposure)
            .toDouble();

    if ((value - _exposure).abs() < 0.02) return; // Skip tiny changes
    _setExposure(value); // Same function as the panel slider
  }

  void _onExposureDragEnd([DragEndDetails? details]) {
    if (!_exposureDragging) return;
    setState(() => _exposureDragging = false);
    _restartFocusTimer();
  }

  // ======================= SETTINGS =======================

  Future<void> _cycleFlash() async {
    final c = _readyController;
    if (c == null || _changingFlash || _isCapturing) return;
    final next = switch (_flashMode) {
      FlashMode.off => FlashMode.always,
      FlashMode.always => FlashMode.auto,
      _ => FlashMode.off,
    };
    _changingFlash = true;
    try {
      await c.setFlashMode(next);
      if (!mounted || c != _controller) return;
      setState(() {
        _flashMode = next;
        _showExposureSlider = false;
      });
    } on CameraException catch (e) {
      if (!mounted || c != _controller) return;
      debugPrint('Flash rejected: ${e.code}');
      _showMessage('Flash ${flashLabel(next)} is unavailable on this camera.');
    } finally {
      _changingFlash = false;
    }
  }

  void _cycleTimer() {
    setState(() {
      _timerSeconds = switch (_timerSeconds) {
        0 => 3,
        3 => 10,
        _ => 0,
      };
      _showExposureSlider = false;
    });
  }

  void _cycleAspect() {
    setState(() => _showExposureSlider = false);
    context.read<OverlayProvider>().cycleFrameRatio();
  }

  void _openSettings() {
    _closeMenu();
    _showMessage('More settings coming soon');
  }

  void _toggleExposureSlider() {
    setState(() => _showExposureSlider = !_showExposureSlider);
  }

  void _setExposure(double value) {
    setState(() => _exposure = value);
    final c = _readyController;
    if (c == null) return;
    final revision = ++_biasSerial;
    bool current() => mounted && c == _controller && revision == _biasSerial;
    // Skip superseded drag samples. Bias changes leave the metering point alone.
    _biasUpdate = _biasUpdate.then((_) async {
      if (!current()) return;
      try {
        final applied = await c.setExposureOffset(value);
        if (current() && !_exposureDragging && applied != value) {
          setState(() => _exposure = applied);
        }
      } on CameraException catch (e) {
        debugPrint('Could not set exposure: ${e.code}');
      }
    });
  }

  void _resetExposure() => _setExposure(0.0);

  void _toggleMenu() {
    setState(() {
      _menuOpen = !_menuOpen;
      if (!_menuOpen) _showExposureSlider = false;
    });
  }

  void _closeMenu() {
    setState(() {
      _menuOpen = false;
      _showExposureSlider = false;
    });
  }

  // ======================= POSE REFERENCE =======================

  Future<void> _pickReference() async {
    if (_menuOpen) _closeMenu();
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const SavedPosesScreen(pickMode: true)),
    );
  }

  // ======================= TAKING PHOTOS =======================

  Future<void> _takePhoto() async {
    if (_isCapturing || _changingFlash) return;
    if (_readyController == null) {
      if (_isSimulator) {
        _showMessage('No camera available on the Simulator');
      } else if (_cameraStartFailed && !_isLoading) {
        _showMessage('Check camera access in Settings, then try again.');
        final camera = _activeCamera;
        if (camera != null) {
          await _startCamera(camera);
        } else {
          setState(() => _isLoading = true);
          await _setupCameras();
        }
      }
      return;
    }
    _isCapturing = true;

    try {
      for (var s = _timerSeconds; s > 0; s--) {
        if (!mounted) return;
        setState(() => _countdown = s);
        await Future.delayed(const Duration(seconds: 1));
      }
      if (!mounted) return;
      setState(() => _countdown = null);

      final c = _readyController;
      if (c == null) return;

      final ratio = context.read<OverlayProvider>().frameRatio.aspectRatio;
      final rotation = _tilt.photoRotation;

      await _biasUpdate;
      if (!mounted || c != _readyController) return;
      final capture = c.takePicture();
      setState(() => _shutterSerial++);
      final XFile shot = await capture;

      File photo;
      try {
        photo = await cropPhotoFile(shot.path, ratio, rotateDegrees: rotation);
      } catch (e) {
        debugPrint('Could not crop/rotate photo');
        photo = File(shot.path);
      }

      if (!mounted) return;

      // CHANGED: SETTINGS: read the settings before any more waiting
      // CHANGED: CLICKS: read everything before any more waiting
      final settings = context.read<SettingsProvider>();
      final overlay = context.read<OverlayProvider>();
      final clicks = context.read<ClicksProvider>();

      // Always kept in Your clicks (the circle updates on its own)
      final kept = await clicks.add(photo);
      await settings.load();

      if (!settings.keepPoseAfterPhoto) overlay.clearReferenceImage();

      // Also copied to the Photos app if that setting is on
      if (settings.savePhotosToLibrary) {
        await Gal.putImage(kept.path);
        await PhotoStorage.markSaved(kept);
      }
    } on CameraException catch (e) {
      debugPrint('Could not take photo: ${e.code}');
      if (mounted) _showMessage('Could not take the photo');
    } on GalException catch (e) {
      debugPrint('Could not save photo: ${e.type}');
      if (mounted) _showMessage('Photo taken, but not saved to Photos');
    } finally {
      _isCapturing = false;
      if (mounted && _countdown != null) setState(() => _countdown = null);
    }
  }

  /// CHANGED: CLICKS: the circle opens Your clicks
  void _openClicks() {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const ClicksScreen()));
  }
  // ======================= UI =======================

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final overlay = context.watch<OverlayProvider>();

    const topBarHeight = 64.0;
    const controlsHeight = 76.0;
    const sliderHeight = 44.0;

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final w = box.maxWidth;
            final h = box.maxHeight;
            // Reserve the full shutter and its press animation on short phones.
            final lastRow = h - controlsHeight - 10;
            final fourHeight = math.min(w * 4 / 3, lastRow - topBarHeight - 8);
            final fourBottom = topBarHeight + fourHeight;
            final tallHeight = math.min(h, w * 16 / 9);
            final controlsTop = math.min(
              lastRow,
              math.max(
                fourBottom + 8,
                (fourBottom + tallHeight - controlsHeight) / 2,
              ),
            );
            final frameHeight = switch (overlay.frameRatio) {
              FrameRatio.fourByThree => fourHeight,
              FrameRatio.square => math.min(w, fourHeight),
              FrameRatio.sixteenByNine => tallHeight,
            };
            final frameTop = switch (overlay.frameRatio) {
              FrameRatio.fourByThree => topBarHeight,
              FrameRatio.square =>
                topBarHeight + (fourHeight - frameHeight) / 2,
              FrameRatio.sixteenByNine => 0.0,
            };
            final screenWidth = frameHeight * overlay.frameRatio.aspectRatio;
            final frameLeft = (w - screenWidth) / 2;
            final frameBottom = frameTop + frameHeight;
            final sliderTop =
                math.min(fourBottom, controlsTop) - sliderHeight - 12;
            // Keep the expanded dial as well as its buttons clear of the slider.
            final dialBase = math.min(
              frameBottom,
              overlay.hasReference
                  ? sliderTop - 8
                  : math.min(fourBottom, controlsTop),
            );
            const lensButtonsLift = 12.0;
            return MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.12,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Layer 1: the frame
                  // CHANGED: PINCH FIX: no Listener here any more (pinch is in HomeScreen)
                  Positioned(
                    top: frameTop,
                    left: frameLeft,
                    width: screenWidth,
                    height: frameHeight,
                    child: _buildFrame(overlay),
                  ),

                  if (_countdown != null)
                    Positioned(
                      top: frameTop,
                      left: frameLeft,
                      width: screenWidth,
                      height: frameHeight,
                      child: IgnorePointer(
                        child: Center(
                          child: _Rotating(
                            turns: _tilt.iconTurns,
                            child: Text(
                              '$_countdown',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 96,
                                fontWeight: FontWeight.w200,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),

                  // Layer 2: zoom stops + dial
                  Positioned(
                    top: frameTop,
                    left: frameLeft,
                    width: screenWidth,
                    height: frameHeight,
                    child: _namedLenses
                        ? Stack(
                            children: [
                              Positioned(
                                left: 0,
                                right: 0,
                                bottom:
                                    frameBottom - dialBase + lensButtonsLift,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    for (final lens in Lens.values)
                                      if (_backCameras.containsKey(lens))
                                        TextButton(
                                          style: TextButton.styleFrom(
                                            backgroundColor: Colors.black54,
                                            foregroundColor: _lens == lens
                                                ? kCameraYellow
                                                : Colors.white,
                                          ),
                                          onPressed: _isLoading || _isCapturing
                                              ? null
                                              : () {
                                                  _lens = lens;
                                                  _zoom = 1;
                                                  _startCamera(
                                                    _backCameras[lens]!,
                                                  );
                                                },
                                          child: Text(switch (lens) {
                                            Lens.ultraWide => 'Ultra',
                                            Lens.wide => 'Main',
                                            Lens.telephoto => 'Tele',
                                          }),
                                        ),
                                  ],
                                ),
                              ),
                            ],
                          )
                        : ZoomControls(
                            zoom: _zoom,
                            profile: _profile,
                            onZoomChanged: _setZoom,
                            dialBase: dialBase - frameTop,
                            lensButtonsLift: lensButtonsLift,
                          ),
                  ),

                  // Layer 3: top bar
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: topBarHeight,
                    child: _buildTopBar(overlay),
                  ),

                  // Layer 4: bottom buttons
                  Positioned(
                    top: controlsTop,
                    left: 0,
                    right: 0,
                    height: controlsHeight,
                    child: _buildBottomControls(),
                  ),

                  // Layer 5: opacity bar
                  if (overlay.hasReference)
                    Positioned(
                      top: sliderTop,
                      left: 16,
                      right: 16,
                      height: sliderHeight,
                      child: _buildOpacitySlider(overlay),
                    ),
                  // NEW: GRID: draw above the preview and pose, inside the frame.

                  // Layers 6 and 7: settings panel
                  if (_menuOpen) ...[
                    Positioned.fill(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _closeMenu,
                      ),
                    ),
                    Positioned(
                      top: topBarHeight + 8,
                      bottom: h - controlsTop + 8,
                      left: 16,
                      right: 16,
                      // Keep the empty space below the panel tappable for dismissal.
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: SingleChildScrollView(
                          child: CameraSettingsPanel(
                            flashMode: _flashMode,
                            timerSeconds: _timerSeconds,
                            exposure: _exposure,
                            minExposure: _minExposure,
                            maxExposure: _maxExposure,
                            aspectLabel: overlay.frameRatio.label,
                            showExposureSlider: _showExposureSlider,
                            onFlashTap: _cycleFlash,
                            onTimerTap: _cycleTimer,
                            onExposureTap: _toggleExposureSlider,
                            onExposureChanged: _setExposure,
                            onExposureClose: _closeMenu,
                            onExposureReset: _resetExposure,
                            onAspectTap: _cycleAspect,
                            onSettingsTap: _openSettings,
                            // NEW: GRID: toggling it also closes the exposure slider.
                            showGrid: _showGrid,
                            onGridTap: () => setState(() {
                              _showGrid = !_showGrid;
                              _showExposureSlider = false;
                            }),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  /// CHANGED: FOCUS: tap, hold and vertical drag live on the frame
  Widget _buildFrame(OverlayProvider overlay) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final frame = constraints.biggest;
        final canDragExposure = _focusPoint != null;

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => _targetPoint(d.localPosition, frame),
          onLongPressStart: (d) =>
              _targetPoint(d.localPosition, frame, lock: true),
          // Vertical drag only exists while a box is showing,
          // so it never competes with swipes the rest of the time
          onVerticalDragStart: canDragExposure ? _onExposureDragStart : null,
          onVerticalDragUpdate: canDragExposure ? _onExposureDragUpdate : null,
          onVerticalDragEnd: canDragExposure ? _onExposureDragEnd : null,
          onVerticalDragCancel: canDragExposure
              ? () => _onExposureDragEnd()
              : null,
          child: ClipRect(
            child: Stack(
              fit: StackFit.expand,
              children: [
                _buildCameraLayer(),

                if (overlay.hasReference && overlay.showOverlay)
                  Opacity(
                    opacity: overlay.opacity,
                    child: Image.file(
                      overlay.referenceImage!,
                      fit: BoxFit.cover,
                    ),
                  ),

                if (_showGrid)
                  const Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(painter: _CameraGridPainter()),
                    ),
                  ),

                // NEW: FOCUS: drawn last, so it sits above the pose and grid
                Positioned.fill(
                  child: FocusOverlay(
                    point: _focusPoint,
                    serial: _focusSerial,
                    exposure: _exposure,
                    locked: _aeAfLocked,
                    dimmed: _focusDimmed,
                    dragging: _exposureDragging,
                  ),
                ),
                if (_shutterSerial > 0)
                  ShutterBlink(key: ValueKey(_shutterSerial)),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCameraLayer() {
    if (_isLoading) {
      return const ColoredBox(color: Colors.black);
    }

    final controller = _controller;
    if (controller == null ||
        !controller.value.isInitialized ||
        controller.value.previewSize == null) {
      if (!_isSimulator) return const ColoredBox(color: Colors.black);
      return _CameraPlaceholder(
        zoomText: _demoMode
            ? '${_backProfile.name} ($_modelId)\n'
                  'Simulated zoom: ${zoomLabel(_zoom)}×'
            : null,
      );
    }

    final previewSize = controller.value.previewSize!;
    return FittedBox(
      fit: BoxFit.cover,
      child: SizedBox(
        width: previewSize.height,
        height: previewSize.width,
        child: CameraPreview(controller),
      ),
    );
  }

  Widget _buildTopBar(OverlayProvider overlay) {
    const pillColor = Color.fromARGB(255, 32, 31, 31);
    final turns = _tilt.iconTurns;

    final compact = MediaQuery.sizeOf(context).width < 390;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 16, vertical: 8),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: LiquidPress(
              enabled: overlay.hasReference, // No wobble while disabled
              child: Container(
                decoration: const BoxDecoration(
                  color: pillColor,
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  onPressed: overlay.hasReference
                      ? overlay.toggleOverlay
                      : null,
                  icon: _Rotating(
                    turns: turns,
                    child: Icon(
                      overlay.showOverlay
                          ? CupertinoIcons.eye
                          : CupertinoIcons.eye_slash,
                    ),
                  ),
                  color: Colors.white,
                  disabledColor: Colors.white,
                  tooltip: 'Show or hide reference',
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.center,
            child: LiquidPress(
              stretch: 0.1, // Wide button: smaller stretch looks better
              child: TextButton(
                onPressed: _pickReference,
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundColor: pillColor,
                  shape: const StadiumBorder(),
                  padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 12),
                  minimumSize: const Size(44, 48),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.add_photo_alternate_outlined,
                        size: compact ? 22 : 28,
                      ),
                      SizedBox(width: compact ? 6 : 12),
                      Text(
                        overlay.hasReference ? 'Change pose' : 'Add pose',
                        maxLines: 1,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: LiquidPress(
              stretch: 0.1,
              child: Container(
                decoration: BoxDecoration(
                  color: pillColor,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      onPressed: _cycleFlash,
                      icon: _Rotating(
                        turns: turns,
                        child: Icon(flashIcon(_flashMode)),
                      ),
                      color: _flashMode == FlashMode.off
                          ? Colors.white
                          : kCameraYellow,
                      tooltip: 'Flash ${flashLabel(_flashMode)}',
                    ),
                    IconButton(
                      onPressed: _toggleMenu,
                      icon: _Rotating(
                        turns: turns,
                        child: Icon(
                          _menuOpen ? CupertinoIcons.xmark : Icons.apps,
                        ),
                      ),
                      color: Colors.white,
                      tooltip: 'Camera settings',
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// CHANGED: LIQUID: thumbnail, shutter and flip all wobble
  Widget _buildBottomControls() {
    final turns = _tilt.iconTurns;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // CHANGED: CLICKS: shows the latest click and opens Your clicks
          LiquidPress(
            child: _Rotating(
              turns: turns,
              child: _PhotoThumbnail(
                photo: context.watch<ClicksProvider>().latest,
                onTap: _openClicks,
              ),
            ),
          ),
          LiquidPress(
            stretch: 0.08, // Shutter: a gentler squish
            child: _ShutterButton(onPressed: _takePhoto),
          ),
          LiquidPress(
            enabled: _canFlip,
            child: _Rotating(
              turns: turns,
              child: _RoundIconButton(
                icon: CupertinoIcons.arrow_2_circlepath,
                onPressed: _canFlip ? _flipCamera : null,
                tooltip: 'Switch camera',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOpacitySlider(OverlayProvider overlay) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: Colors.black54,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: overlay.clearReferenceImage,
            icon: const Icon(CupertinoIcons.xmark, size: 18),
            color: Colors.white,
            tooltip: 'Remove reference',
          ),
          Expanded(
            child: Slider(
              value: overlay.opacity,
              onChanged: overlay.showOverlay ? overlay.setOpacity : null,
              activeColor: Colors.white,
              inactiveColor: Colors.white24,
            ),
          ),
          SizedBox(
            width: 44,
            child: Text(
              '${(overlay.opacity * 100).round()}%',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _Rotating extends StatelessWidget {
  const _Rotating({required this.turns, required this.child});

  final double turns;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedRotation(
      turns: turns,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
      child: child,
    );
  }
}

class _PhotoThumbnail extends StatelessWidget {
  const _PhotoThumbnail({required this.photo, required this.onTap});

  final File? photo;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final photo = this.photo;
    return Semantics(
      button: true,
      label: 'Latest photo',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color.fromARGB(255, 31, 31, 31),
            border: Border.all(color: Colors.white24, width: 2),
          ),
          child: photo == null
              ? null
              : ClipOval(child: Image.file(photo, fit: BoxFit.cover)),
        ),
      ),
    );
  }
}

class _PhotoViewer extends StatelessWidget {
  const _PhotoViewer({required this.photo});

  final File photo;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
      ),
      body: Center(child: InteractiveViewer(child: Image.file(photo))),
    );
  }
}

class _ShutterButton extends StatelessWidget {
  const _ShutterButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Take photo',
      child: GestureDetector(
        onTap: onPressed,
        child: Container(
          width: 76,
          height: 76,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 4),
          ),
          child: const DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ),
    );
  }
}

class _CameraPlaceholder extends StatelessWidget {
  const _CameraPlaceholder({this.zoomText});

  final String? zoomText;

  @override
  Widget build(BuildContext context) {
    final zoomText = this.zoomText;
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.photo_camera_outlined,
              size: 48,
              color: Colors.white54,
            ),
            const SizedBox(height: 12),
            const Text(
              'No camera available',
              style: TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 4),

            if (zoomText != null) ...[
              const SizedBox(height: 8),
              Text(
                zoomText,
                textAlign: TextAlign.center,
                style: const TextStyle(color: kCameraYellow, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({
    required this.icon,
    required this.onPressed,
    required this.tooltip,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      icon: Icon(icon, size: 28),
      color: Colors.white,
      disabledColor: Colors.white,
      style: IconButton.styleFrom(
        backgroundColor: Colors.white24,
        disabledBackgroundColor: const Color.fromARGB(255, 31, 31, 31),
        fixedSize: const Size(56, 56),
      ),
    );
  }
}

// NEW: GRID: two vertical and two horizontal rule-of-thirds lines.
class _CameraGridPainter extends CustomPainter {
  const _CameraGridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color =
          const Color(0x66FFFFFF) // White at 40% opacity.
      ..strokeWidth = 1;

    for (final fraction in const [1 / 3, 2 / 3]) {
      final x = size.width * fraction;
      final y = size.height * fraction;

      canvas.drawLine(Offset(x, 0), Offset(x, size.height), line);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
  }

  @override
  bool shouldRepaint(covariant _CameraGridPainter oldDelegate) => false;
}
