/// How the user is holding the phone (the screen itself stays portrait).
/// Each position stores:
///  - iconTurns: how far to rotate icons so they look upright (1.0 = full circle)
///  - photoRotation: degrees to rotate the saved photo (+ = clockwise)
enum DeviceTilt {
  portrait(0, 0),
  landscapeLeft(0.25, -90), // Top of the phone points LEFT
  landscapeRight(-0.25, 90), // Top of the phone points RIGHT
  upsideDown(0.5, 180);

  const DeviceTilt(this.iconTurns, this.photoRotation);

  final double iconTurns;
  final int photoRotation;
}

/// Works out the phone's position from the accelerometer.
/// x = gravity along the phone's width, y = gravity along its height.
/// Upright: y is about +9.8. Turned left: x is about +9.8.
///
/// [current] is returned when the reading is unclear
/// (phone lying flat, or tilted halfway), so icons don't flicker.
DeviceTilt tiltFromAccelerometer(double x, double y, DeviceTilt current) {
  const flatLimit = 5.0; // Below this on both sides = phone is lying flat
  const margin = 2.0; // One side must clearly win before we switch

  if (x.abs() < flatLimit && y.abs() < flatLimit) return current;

  if (x.abs() > y.abs() + margin) {
    return x > 0 ? DeviceTilt.landscapeLeft : DeviceTilt.landscapeRight;
  }
  if (y.abs() > x.abs() + margin) {
    return y > 0 ? DeviceTilt.portrait : DeviceTilt.upsideDown;
  }
  return current;
}
