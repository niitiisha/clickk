import 'dart:async'; // Timer
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/lens.dart';
import 'camera_settings_panel.dart'; // kCameraYellow

/// Circle radius as a share of the screen width (measured from the iPhone)
const double kDialRadiusFactor = 0.555;

/// Angle per zoom step (log scale). Bigger = marks further apart.
const double kRadiansPerLogZoom = 0.436;

// ---------- CHANGED: SPACING: tick gap shrinks smoothly from min to max ----------
/// Gap between ticks at the LOWEST zoom (e.g. 0.5×), in pixels
const double kTickGapStart = 7.0;

/// Gap between ticks at the HIGHEST zoom (e.g. 40×), in pixels
const double kTickGapEnd = 2.5;

// ---------- CHANGED: ERASER: clean gap around the needle ----------
/// Ticks closer than this to the needle (pixels, each side) are hidden
const double kNeedleGap = 6.0;

/// After the gap, ticks fade back in over this distance (pixels)
const double kNeedleFade = 7.0;

/// CHANGED: ERASER: small soft shadow behind the yellow value text only
const double kValueShadowWidth = 0;
const double kValueShadowHeight = 0;

/// Lens buttons + the rotating dial. Covers the whole frame (clipped to it).
class ZoomControls extends StatefulWidget {
  const ZoomControls({
    super.key,
    required this.zoom,
    required this.profile,
    required this.onZoomChanged,
    required this.dialBase,
    this.lensButtonsLift = 12,
  });

  final double zoom;
  final CameraProfile profile;
  final ValueChanged<double> onZoomChanged;

  /// Where the arc meets the screen edges, measured from the top of the frame
  final double dialBase;

  /// How far above dialBase the lens buttons sit
  final double lensButtonsLift;

  @override
  State<ZoomControls> createState() => _ZoomControlsState();
}

class _ZoomControlsState extends State<ZoomControls> {
  bool _dialVisible = false;
  Timer? _hideTimer;
  double _dragStartZoom = 1;
  double _dragDistance = 0;
  double _radius = 220;

  @override
  void dispose() {
    _hideTimer?.cancel();
    super.dispose();
  }

  void _onDragStart(DragStartDetails _) {
    _hideTimer?.cancel();
    _dragStartZoom = widget.zoom;
    _dragDistance = 0;
    setState(() => _dialVisible = true);
  }

  void _onDragUpdate(DragUpdateDetails details) {
    _dragDistance += details.delta.dx;

    // Pixels → angle → zoom. Drag LEFT = zoom IN.
    final angle = _dragDistance / _radius;
    final raw = _dragStartZoom * math.exp(-angle / kRadiansPerLogZoom);
    final p = widget.profile;
    final zoom = raw.clamp(p.minZoom, p.maxZoom).toDouble();

    // At the end of the scale, restart counting so dragging back responds at once
    if (zoom != raw) {
      _dragStartZoom = zoom;
      _dragDistance = 0;
    }
    widget.onZoomChanged(zoom);
  }

  void _onDragEnd(DragEndDetails _) {
    _hideTimer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _dialVisible = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final g = DialGeometry.of(size.width, widget.dialBase);
        _radius = g.radius;

        return Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: _dialVisible ? 1 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: CustomPaint(
                    painter: _DialPainter(
                      zoom: widget.zoom,
                      profile: widget.profile,
                      geometry: g,
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: size.height - widget.dialBase + widget.lensButtonsLift,
              child: Align(
                alignment: Alignment.bottomCenter,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragStart: _onDragStart,
                  onHorizontalDragUpdate: _onDragUpdate,
                  onHorizontalDragEnd: _onDragEnd,
                  child: AnimatedOpacity(
                    opacity: _dialVisible ? 0 : 1,
                    duration: const Duration(milliseconds: 200),
                    child: _buildStopRow(),
                  ),
                ),
              ),
            ),
            if (_dialVisible)
              Positioned(
                left: 0,
                right: 0,
                top: g.top,
                bottom: 0,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragStart: _onDragStart,
                  onHorizontalDragUpdate: _onDragUpdate,
                  onHorizontalDragEnd: _onDragEnd,
                ),
              ),
          ],
        );
      },
    );
  }

  /// One button per zoom stop (includes 2× and 8× crops)
  Widget _buildStopRow() {
    final stops = widget.profile.stops;

    var active = stops.first;
    for (final s in stops) {
      if (widget.zoom >= s.factor - 0.001) active = s;
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final stop in stops)
            GestureDetector(
              onTap: () => widget.onZoomChanged(stop.factor),
              child: Container(
                width: stop == active ? 42 : 36,
                height: stop == active ? 42 : 36,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: Color.fromARGB(137, 74, 73, 73),
                  shape: BoxShape.circle,
                ),
                child: Text(
                  stop == active
                      ? '${zoomLabel(widget.zoom)}×'
                      : zoomLabel(stop.factor),
                  style: TextStyle(
                    color: stop == active ? kCameraYellow : Colors.white,
                    fontSize: stop == active ? 13 : 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The circle's size and position. Its arc crosses the screen edges at [base].
class DialGeometry {
  DialGeometry._(this.center, this.radius, this.top, this.halfSpan);

  final Offset center;
  final double radius;
  final double top;
  final double halfSpan;

  factory DialGeometry.of(double width, double base) {
    final halfWidth = width / 2;
    final radius = width * kDialRadiusFactor;
    final rise = radius - math.sqrt(radius * radius - halfWidth * halfWidth);
    final top = base - rise;
    return DialGeometry._(
      Offset(halfWidth, top + radius),
      radius,
      top,
      math.asin(halfWidth / radius),
    );
  }
}

/// Fixed needle at the top; ticks and labels turn with the zoom.
class _DialPainter extends CustomPainter {
  _DialPainter({
    required this.zoom,
    required this.profile,
    required this.geometry,
  });

  final double zoom;
  final CameraProfile profile;
  final DialGeometry geometry;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);

    final c = geometry.center;
    final r = geometry.radius;
    const up = -math.pi / 2;
    final edgeY = c.dy - r; // Top of the arc

    canvas.drawCircle(
      c,
      r,
      Paint()..color = Colors.black.withValues(alpha: 0.45),
    );

    double angleOf(double z) =>
        up + (math.log(z) - math.log(zoom)) * kRadiansPerLogZoom;

    // Fade near the screen edges
    double edgeFade(double a) =>
        ((geometry.halfSpan + 0.1 - (a - up).abs()) / 0.35).clamp(0.0, 1.0);

    // CHANGED: ERASER: 0 inside the gap around the needle, back to 1 after the fade
    double needleFade(double a) {
      final distance =
          (a - up).abs() * r; // Pixels from the needle along the arc
      return ((distance - kNeedleGap) / kNeedleFade).clamp(0.0, 1.0);
    }

    Offset pointAt(double a, double radius) =>
        c + Offset(math.cos(a), math.sin(a)) * radius;

    // CHANGED: SPACING: walk along the arc from min zoom to max zoom.
    // The gap shrinks smoothly (7 px → 2.5 px), so ticks get steadily closer.
    final startA = angleOf(profile.minZoom);
    final endA = angleOf(profile.maxZoom);
    final totalA = endA - startA;

    var a = startA;
    var i = 0;
    while (a <= endA + 0.0001) {
      final alpha = edgeFade(a) * needleFade(a); // CHANGED: ERASER
      if (alpha > 0) {
        final isMedium = i % 5 == 0; // Every 5th tick is a bit longer
        canvas.drawLine(
          pointAt(a, r - 4),
          pointAt(a, r - (isMedium ? 14 : 10)),
          Paint()
            ..color = Colors.white.withValues(
              alpha: (isMedium ? 0.75 : 0.4) * alpha,
            )
            ..strokeWidth = 1.2,
        );
      }

      // How far along the scale we are (0 = min zoom, 1 = max zoom)
      final t = totalA <= 0 ? 1.0 : ((a - startA) / totalA).clamp(0.0, 1.0);
      final gap = kTickGapStart + (kTickGapEnd - kTickGapStart) * t;
      a += gap / r; // Pixels → angle
      i++;
    }

    // Big mark + label for every stop, plus max zoom
    final marks = {for (final s in profile.stops) s.factor, profile.maxZoom};
    for (final value in marks) {
      final ma = angleOf(value);
      final alpha = edgeFade(ma);
      if (alpha <= 0) continue;

      // CHANGED: ERASER: big ticks are erased near the needle too
      final tickAlpha = alpha * needleFade(ma);
      if (tickAlpha > 0) {
        canvas.drawLine(
          pointAt(ma, r - 4),
          pointAt(ma, r - 20),
          Paint()
            ..color = Colors.white.withValues(alpha: tickAlpha)
            ..strokeWidth = 2,
        );
      }

      if ((ma - up).abs() < 0.12) continue; // The yellow value goes here

      _drawRotated(
        canvas,
        dialLabel(value),
        pointAt(ma, r - 34),
        ma,
        TextStyle(color: Colors.white.withValues(alpha: alpha), fontSize: 15),
      );

      final mm = profile.mmFor(value);
      if (mm != null) {
        _drawRotated(
          canvas,
          '${mm}MM',
          pointAt(ma, r - 50),
          ma,
          TextStyle(
            color: Colors.white.withValues(alpha: 0.55 * alpha),
            fontSize: 10,
          ),
        );
      }
    }

    // CHANGED: ERASER: small soft shadow ONLY behind the value text,
    // sitting below the ticks so it no longer covers them
    final shadowCenter = Offset(c.dx, edgeY + 40);
    canvas.save();
    canvas.translate(shadowCenter.dx, shadowCenter.dy);
    canvas.scale(kValueShadowWidth / kValueShadowHeight, 1);
    const shadowRadius = kValueShadowHeight / 2;
    canvas.drawCircle(
      Offset.zero,
      shadowRadius,
      Paint()
        ..shader =
            RadialGradient(
              colors: [
                Colors.black.withValues(alpha: 0.6),
                Colors.black.withValues(alpha: 0.0),
              ],
            ).createShader(
              Rect.fromCircle(center: Offset.zero, radius: shadowRadius),
            ),
    );
    canvas.restore();

    // Yellow ▼ at the top edge
    canvas.drawPath(
      Path()
        ..moveTo(c.dx - 5, edgeY + 3)
        ..lineTo(c.dx + 5, edgeY + 3)
        ..lineTo(c.dx, edgeY + 13)
        ..close(),
      Paint()..color = kCameraYellow,
    );

    // Yellow value ("6.4×", plus "100MM" when exactly on a stop)
    _drawText(
      canvas,
      '${dialLabel(zoom)}×',
      Offset(c.dx, edgeY + 34),
      const TextStyle(
        color: kCameraYellow,
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
    );
    final mm = profile.mmFor(zoom);
    if (mm != null) {
      _drawText(
        canvas,
        '${mm}MM',
        Offset(c.dx, edgeY + 50),
        const TextStyle(color: kCameraYellow, fontSize: 10),
      );
    }
  }

  void _drawRotated(
    Canvas canvas,
    String text,
    Offset at,
    double angle,
    TextStyle style,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(angle + math.pi / 2);
    painter.paint(canvas, Offset(-painter.width / 2, -painter.height / 2));
    canvas.restore();
  }

  void _drawText(Canvas canvas, String text, Offset at, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, at - Offset(painter.width / 2, painter.height / 2));
  }

  @override
  bool shouldRepaint(_DialPainter old) =>
      old.zoom != zoom ||
      old.profile != profile ||
      old.geometry.radius != geometry.radius ||
      old.geometry.center != geometry.center;
}
