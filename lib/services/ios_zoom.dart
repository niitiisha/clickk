import 'package:camera/camera.dart';
import 'package:flutter/services.dart';

import 'lens.dart';

/// The same virtual camera drives every stop. AVFoundation routes the capture
/// to a constituent lens based on light, focus distance and zoom.
class IOSZoom {
  const IOSZoom._(this.profile, this.multiplier);
  final CameraProfile profile;
  final double multiplier;
  static const _channel = MethodChannel('click/lenses');

  static Future<CameraDescription?> combined(CameraDescription rear) async {
    if (rear.lensDirection != CameraLensDirection.back) return null;
    try {
      final id = await _channel.invokeMethod<String>('rear');
      if (id == null || id.isEmpty) return null;
      return CameraDescription(
        name: id,
        lensDirection: CameraLensDirection.back,
        sensorOrientation: rear.sensorOrientation,
      );
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  static Future<IOSZoom?> read(String id, double min, double max) async {
    try {
      final data = await _channel.invokeMapMethod<String, dynamic>('scale', id);
      if (data == null) return null;
      return fromSensor(
        min,
        max,
        (data['multiplier'] as num).toDouble(),
        (data['stops'] as List).cast<num>(),
      );
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  static IOSZoom? fromSensor(
    double min,
    double max,
    double multiplier,
    Iterable<num> stops,
  ) {
    if (!min.isFinite ||
        !max.isFinite ||
        min <= 0 ||
        max < min ||
        !multiplier.isFinite ||
        multiplier <= 0) {
      return null;
    }
    final points = <double>{min * multiplier};
    for (final raw in stops) {
      if (raw.isFinite && raw >= min && raw <= max) {
        points.add(raw * multiplier);
      }
    }
    final sorted = points.toList()..sort();
    return IOSZoom._(
      CameraProfile(
        name: 'iOS camera',
        stops: [for (final point in sorted) ZoomStop(point, Lens.wide)],
        maxZoom: max * multiplier,
      ),
      multiplier,
    );
  }

  double sensorZoom(double display) =>
      display.clamp(profile.minZoom, profile.maxZoom) / multiplier;
}
