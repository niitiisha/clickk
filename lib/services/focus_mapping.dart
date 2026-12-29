import 'dart:math' as math;
import 'dart:ui';

/// NEW: FOCUS: converts a tap inside the visible frame into the camera's
/// 0–1 point. The preview is drawn with BoxFit.cover, so in 1:1 and 16:9
/// part of it is cropped off and a simple "tap ÷ frame size" would be wrong.
Offset framePointToCameraPoint({
  required Offset tap,
  required Size frame, // Visible frame on screen
  required Size preview, // Camera preview as drawn (portrait: width < height)
}) {
  if (frame.isEmpty || preview.isEmpty) return const Offset(0.5, 0.5);

  // Same maths as BoxFit.cover
  final scale = math.max(
    frame.width / preview.width,
    frame.height / preview.height,
  );
  final drawnWidth = preview.width * scale;
  final drawnHeight = preview.height * scale;

  // Negative when the preview spills past the frame's edges
  final left = (frame.width - drawnWidth) / 2;
  final top = (frame.height - drawnHeight) / 2;

  final x = ((tap.dx - left) / drawnWidth).clamp(0.0, 1.0).toDouble();
  final y = ((tap.dy - top) / drawnHeight).clamp(0.0, 1.0).toDouble();
  return Offset(x, y);
}
