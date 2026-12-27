import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// FIX: own copy of the camera yellow (no import needed)
const kFocusYellow = Color(0xFFFFD60A);
// ---------- NEW: FOCUS: sizes ----------
const double kFocusBoxSize = 76;
const double kSunTrackWidth = 28;
const double kSunTrackHeight = 140;
const double kSunGap = 6;
const double kSunSize = 22;

/// The sun moves across ±2 EV. Bigger values still work, the sun just stops.
const double kSunEvRange = 2;

/// Drag distance (pixels) for 1 EV of exposure change
const double kExposureDragPixelsPerEv = 80;

/// NEW: FOCUS: draws the focus box, the sun and the AE/AF LOCK label.
/// Drawing only: the camera screen handles the gestures.
class FocusOverlay extends StatelessWidget {
  const FocusOverlay({
    super.key,
    required this.point,
    required this.serial,
    required this.exposure,
    required this.locked,
    required this.dimmed,
    required this.dragging,
  });

  final Offset? point; // Box centre in frame pixels (null = hidden)
  final int serial; // Changes on every tap → replays the pop-in animation
  final double exposure;
  final bool locked;
  final bool dimmed;
  final bool dragging; // Shows the sun's track line

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final frame = constraints.biggest;
          final p = point;

          return Stack(
            children: [
              if (p != null) _indicator(p, frame),
              if (locked)
                const Positioned(
                  top: 12,
                  left: 0,
                  right: 0,
                  child: Center(child: _LockLabel()),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _indicator(Offset p, Size frame) {
    const width = kFocusBoxSize + kSunGap + kSunTrackWidth;

    // Near the right edge, the sun moves to the left of the box
    final sunOnLeft =
        p.dx + kFocusBoxSize / 2 + kSunGap + kSunTrackWidth > frame.width;
    final left = sunOnLeft
        ? p.dx + kFocusBoxSize / 2 - width
        : p.dx - kFocusBoxSize / 2;
    final top = p.dy - kSunTrackHeight / 2;

    final box = TweenAnimationBuilder<double>(
      key: ValueKey(serial), // New tap = animation plays again
      tween: Tween(begin: 1.35, end: 1.0),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutBack,
      builder: (context, scale, child) =>
          Transform.scale(scale: scale, child: child),
      child: const SizedBox.square(
        dimension: kFocusBoxSize,
        child: CustomPaint(painter: _FocusBoxPainter()),
      ),
    );

    final sun = _Sun(exposure: exposure, showTrack: dragging);

    return Positioned(
      // Keep the whole indicator inside the frame
      left: left.clamp(0.0, math.max(0.0, frame.width - width)).toDouble(),
      top: top
          .clamp(0.0, math.max(0.0, frame.height - kSunTrackHeight))
          .toDouble(),
      child: AnimatedOpacity(
        opacity: dimmed ? 0.45 : 1,
        duration: const Duration(milliseconds: 300),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: sunOnLeft
              ? [sun, const SizedBox(width: kSunGap), box]
              : [box, const SizedBox(width: kSunGap), sun],
        ),
      ),
    );
  }
}

/// Sun that moves up (brighter) and down (darker)
class _Sun extends StatelessWidget {
  const _Sun({required this.exposure, required this.showTrack});

  final double exposure;
  final bool showTrack;

  @override
  Widget build(BuildContext context) {
    final t = exposure.clamp(-kSunEvRange, kSunEvRange) / kSunEvRange; // −1…1
    final travel = (kSunTrackHeight - kSunSize) / 2;

    return SizedBox(
      width: kSunTrackWidth,
      height: kSunTrackHeight,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (showTrack)
            Container(width: 1, height: kSunTrackHeight, color: kFocusYellow),
          Transform.translate(
            offset: Offset(0, -t * travel), // Up = brighter
            child: const Icon(
              CupertinoIcons.sun_max_fill,
              color: kFocusYellow,
              size: kSunSize,
            ),
          ),
        ],
      ),
    );
  }
}

/// Yellow square with a small tick in the middle of each side
class _FocusBoxPainter extends CustomPainter {
  const _FocusBoxPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = kFocusYellow
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    canvas.drawRect((Offset.zero & size).deflate(0.6), paint);

    const tick = 6.0;
    final cx = size.width / 2;
    final cy = size.height / 2;
    canvas.drawLine(Offset(cx, 0), Offset(cx, tick), paint);
    canvas.drawLine(
      Offset(cx, size.height),
      Offset(cx, size.height - tick),
      paint,
    );
    canvas.drawLine(Offset(0, cy), Offset(tick, cy), paint);
    canvas.drawLine(
      Offset(size.width, cy),
      Offset(size.width - tick, cy),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _FocusBoxPainter oldDelegate) => false;
}

class _LockLabel extends StatelessWidget {
  const _LockLabel();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: kFocusYellow,
        borderRadius: BorderRadius.circular(4),
      ),
      child: const Text(
        'AE/AF LOCK',
        style: TextStyle(
          color: Colors.black,
          fontSize: 12,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
