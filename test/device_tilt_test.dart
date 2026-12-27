import 'package:click/services/device_tilt.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const start = DeviceTilt.portrait;

  test('upright phone is portrait', () {
    expect(tiltFromAccelerometer(0, 9.8, start), DeviceTilt.portrait);
  });

  test('top pointing left is landscapeLeft', () {
    expect(tiltFromAccelerometer(9.8, 0, start), DeviceTilt.landscapeLeft);
  });

  test('top pointing right is landscapeRight', () {
    expect(tiltFromAccelerometer(-9.8, 0, start), DeviceTilt.landscapeRight);
  });

  test('upside down is upsideDown', () {
    expect(tiltFromAccelerometer(0, -9.8, start), DeviceTilt.upsideDown);
  });

  test('lying flat keeps the last position', () {
    expect(
      tiltFromAccelerometer(0.3, 0.2, DeviceTilt.landscapeLeft),
      DeviceTilt.landscapeLeft,
    );
  });

  test('halfway tilt keeps the last position (no flicker)', () {
    expect(tiltFromAccelerometer(6.5, 6.0, start), DeviceTilt.portrait);
  });
}
