import 'package:flutter/material.dart';

import '../services/pinch_bus.dart';
import '../widgets/camera_page_pill.dart';
import 'camera_screen.dart';
import 'profile_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _cameraPage = 1;

  final _pageController = PageController(initialPage: _cameraPage);
  final _pinch = PinchBus();
  final Map<int, Offset> _touches = {};

  double? _startDistance;
  bool _pinching = false;
  bool _trackpadPinch = false;

  // During a rebuild the outgoing PageView can still be attached.
  bool get _pageReady =>
      _pageController.positions.length == 1 &&
      _pageController.position.hasPixels;

  bool get _onCameraPage =>
      _pageReady && (_pageController.page ?? _cameraPage.toDouble()) > 0.5;

  void _goTo(int page) {
    if (!_pageReady) return;
    if (_pinching) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _pageController.jumpToPage(page);
      return;
    }
    _pageController.animateToPage(
      page,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeInOutCubic,
    );
  }

  void _beginPinch() {
    if (!_pageReady) return;
    setState(() => _pinching = true);
    // Keep the camera in place if a one-finger swipe had started.
    _pageController.jumpToPage(_cameraPage);
    _pinch.start();
  }

  void _finishPinch() {
    debugPrint('CLICK pinch ended: scale=${_pinch.scale.toStringAsFixed(2)}');
    _startDistance = null;
    _trackpadPinch = false;
    _pinch.end();
    setState(() => _pinching = false);
  }

  double _distance() {
    final points = _touches.values.toList();
    return (points[0] - points[1]).distance;
  }

  void _onPointerDown(PointerDownEvent event) {
    if (_trackpadPinch || _touches.length >= 2) return;
    if (!_pinching && !_onCameraPage) return;

    _touches[event.pointer] = event.position;
    if (_touches.length != 2) return;

    if (!_pinching) _beginPinch();
    // CHANGED: take a fresh zoom baseline if a finger is lifted and replaced.
    _pinch.end();
    _pinch.start();

    final distance = _distance();
    // CHANGED: don't store zero or a tiny distance as the starting point.
    _startDistance = distance >= 4.0 ? distance : null;
    debugPrint('CLICK touch pinch: two points detected');
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (!_touches.containsKey(event.pointer)) return;
    _touches[event.pointer] = event.position;
    if (!_pinching || _touches.length != 2) return;

    final distance = _distance();

    // CHANGED: if the points started together, wait for them to separate.
    if (_startDistance == null) {
      if (distance >= 4.0) _startDistance = distance;
      return;
    }

    _pinch.update(distance / _startDistance!);
  }

  void _onPointerEnd(PointerEvent event) {
    if (_touches.remove(event.pointer) == null) return;
    _startDistance = null;
    // Keep the page locked until both fingers are lifted.
    if (_pinching && _touches.isEmpty) _finishPinch();
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black,
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: Listener(
                behavior: HitTestBehavior.translucent,
                onPointerDown: _onPointerDown,
                onPointerMove: _onPointerMove,
                onPointerUp: _onPointerEnd,
                onPointerCancel: _onPointerEnd,

                // CHANGED: handle trackpad zoom if Flutter delivers it as pan/zoom.
                onPointerPanZoomUpdate: (event) {
                  if (!_trackpadPinch) {
                    if (_pinching || !_onCameraPage) return;
                    // A regular trackpad pan has no scale change.
                    if ((event.scale - 1.0).abs() < 0.01) return;
                    _trackpadPinch = true;
                    _beginPinch();
                    debugPrint('CLICK trackpad pinch detected');
                  }
                  _pinch.update(event.scale);
                },
                onPointerPanZoomEnd: (_) {
                  if (_trackpadPinch) _finishPinch();
                },

                child: PageView(
                  controller: _pageController,
                  physics: _pinching
                      ? const NeverScrollableScrollPhysics()
                      : null,
                  children: [
                    ProfileScreen(onBack: () => _goTo(_cameraPage)),
                    CameraScreen(pinch: _pinch),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: CameraPagePill(
                controller: _pageController,
                onSelect: _goTo,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    _pinch.dispose();
    super.dispose();
  }
}
