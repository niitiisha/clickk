import 'dart:io'; // File
import 'dart:isolate'; // Isolate.run: does heavy work in the background
import 'dart:typed_data'; // Uint8List: the raw bytes of an image

import 'package:image/image.dart' as img;

/// Crops a JPEG photo to the given shape (width ÷ height), keeping the centre,
/// then rotates it by [rotateDegrees] (+ = clockwise).
Uint8List cropToRatio(
  Uint8List jpegBytes,
  double aspectRatio, {
  int rotateDegrees = 0, // 0 = keep upright
}) {
  final decoded = img.decodeJpg(jpegBytes);
  if (decoded == null) {
    throw const FormatException('The photo is not a JPEG image');
  }

  // Apply any "rotate me" note from the camera, so width/height are correct
  var photo = img.bakeOrientation(decoded);

  final width = photo.width;
  final height = photo.height;
  final currentRatio = width / height;

  final needsCrop = (currentRatio - aspectRatio).abs() >= 0.01;
  final needsRotate = rotateDegrees % 360 != 0;

  // Nothing to do: keep the original, no quality loss
  if (!needsCrop && !needsRotate) return jpegBytes;

  // 1) Crop in portrait first, so it matches what the preview showed
  if (needsCrop) {
    int cropX = 0, cropY = 0, cropWidth = width, cropHeight = height;

    if (currentRatio > aspectRatio) {
      // Too WIDE → cut equal strips from left and right
      cropWidth = (height * aspectRatio).round();
      cropX = (width - cropWidth) ~/ 2;
    } else {
      // Too TALL → cut equal strips from top and bottom
      cropHeight = (width / aspectRatio).round();
      cropY = (height - cropHeight) ~/ 2;
    }

    photo = img.copyCrop(
      photo,
      x: cropX,
      y: cropY,
      width: cropWidth,
      height: cropHeight,
    );
  }

  // 2) Turn the pixels so a sideways shot becomes landscape
  if (needsRotate) {
    photo = img.copyRotate(photo, angle: rotateDegrees);
  }

  return img.encodeJpg(photo, quality: 95);
}

/// Reads the photo at [path], crops + rotates it in the background,
/// and saves the result as a new file.
Future<File> cropPhotoFile(
  String path,
  double aspectRatio, {
  int rotateDegrees = 0,
}) async {
  final original = File(path);
  final bytes = await original.readAsBytes();

  final resultBytes = await Isolate.run(
    () => cropToRatio(bytes, aspectRatio, rotateDegrees: rotateDegrees),
  );

  final output = File(
    '${original.parent.path}/click_${DateTime.now().millisecondsSinceEpoch}.jpg',
  );
  await output.writeAsBytes(resultBytes);
  return output;
}
