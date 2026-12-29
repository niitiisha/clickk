import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image/image.dart' as img;

const accountPoseLimit = 30;
const maxCloudBytes = 400000;
const poseLimitMessage =
    'You can save up to $accountPoseLimit poses across all collections. Delete a pose to add another.';

class PoseLimitReached implements Exception {
  const PoseLimitReached();
}

// The platform decoder handles iPhone HEIC. Rebuild from pixels to exclude EXIF/GPS.
Future<Uint8List> cloudCopy(File file) async {
  final buffer = await ui.ImmutableBuffer.fromFilePath(file.path);
  try {
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    try {
      final wide = descriptor.width >= descriptor.height;
      final resize = (wide ? descriptor.width : descriptor.height) > 1600;
      final codec = await descriptor.instantiateCodec(
        targetWidth: resize && wide ? 1600 : null,
        targetHeight: resize && !wide ? 1600 : null,
      );
      try {
        final frame = await codec.getNextFrame();
        final image = frame.image;
        try {
          final rgba = await image.toByteData(
            format: ui.ImageByteFormat.rawStraightRgba,
          );
          if (rgba == null) throw const FormatException('Cannot decode pose');
          final w = image.width, h = image.height;
          return await encodeCloudImage(rgba.buffer.asUint8List(), w, h);
        } finally {
          image.dispose();
        }
      } finally {
        codec.dispose();
      }
    } finally {
      descriptor.dispose();
    }
  } finally {
    buffer.dispose();
  }
}

Future<Uint8List> encodeCloudImage(Uint8List bytes, int width, int height) =>
    Isolate.run(() {
      var photo = img.Image.fromBytes(
        width: width,
        height: height,
        bytes: bytes.buffer,
        bytesOffset: bytes.offsetInBytes,
        numChannels: 4,
      );
      while (true) {
        for (final quality in [90, 78, 65]) {
          final jpeg = img.encodeJpg(photo, quality: quality);
          if (jpeg.length <= maxCloudBytes) return jpeg;
        }
        if (photo.width <= 1 && photo.height <= 1)
          throw const FormatException('Image too large');
        photo = img.copyResize(
          photo,
          width: (photo.width * 0.75).floor().clamp(1, photo.width),
          height: (photo.height * 0.75).floor().clamp(1, photo.height),
        );
      }
    });
