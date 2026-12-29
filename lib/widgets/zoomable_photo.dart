import 'package:flutter/material.dart';

class ZoomablePhoto extends StatefulWidget {
  const ZoomablePhoto({
    super.key,
    required this.child,
    required this.onZoomChanged,
  });
  final Widget child;
  final ValueChanged<bool> onZoomChanged;
  @override
  State<ZoomablePhoto> createState() => _ZoomablePhotoState();
}

class _ZoomablePhotoState extends State<ZoomablePhoto>
    with SingleTickerProviderStateMixin {
  final _transform = TransformationController();
  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
  )..addListener(_tick);
  late Matrix4Tween _path;
  Offset _tap = Offset.zero;
  bool _zoomed = false;

  void _setZoomed(bool value) {
    if (_zoomed == value) return;
    setState(() => _zoomed = value);
    widget.onZoomChanged(value);
  }

  void _tick() {
    final t = Curves.easeInOutCubic.transform(_motion.value);
    _transform.value = _path.transform(t);
    if (t == 1) _setZoomed(_transform.value.getMaxScaleOnAxis() > 1.01);
  }

  void _toggle() {
    _motion.stop();
    final current = _transform.value;
    final zoomIn = current.getMaxScaleOnAxis() <= 1.01;
    // Keep the image point under the finger stationary throughout the zoom.
    final anchor = _transform.toScene(_tap);
    final target = zoomIn
        ? Matrix4.diagonal3Values(2, 2, 1)
        : Matrix4.identity();
    if (zoomIn)
      target.setTranslationRaw(
        _tap.dx - 2 * anchor.dx,
        _tap.dy - 2 * anchor.dy,
        0,
      );
    _path = Matrix4Tween(begin: current.clone(), end: target);
    _setZoomed(true);
    if (MediaQuery.disableAnimationsOf(context)) {
      _motion.value = 1;
    } else {
      _motion.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    _transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onDoubleTapDown: (details) => _tap = details.localPosition,
    onDoubleTap: _toggle,
    child: InteractiveViewer(
      transformationController: _transform,
      minScale: 1,
      maxScale: 5,
      panEnabled: _zoomed,
      onInteractionStart: (_) => _motion.stop(),
      onInteractionEnd: (_) =>
          _setZoomed(_transform.value.getMaxScaleOnAxis() > 1.01),
      child: SizedBox.expand(child: widget.child),
    ),
  );
}
