import 'package:click/services/photo_cropper.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  // Fake camera photo: 300 wide × 400 tall (portrait 3:4, like an iPhone photo)
  final fakePhoto = img.encodeJpg(img.Image(width: 300, height: 400));

  test('4:3 upright keeps the photo as it is', () {
    final result = img.decodeJpg(cropToRatio(fakePhoto, 3 / 4))!;
    expect(result.width, 300);
    expect(result.height, 400);
  });

  test('1:1 makes a square', () {
    final result = img.decodeJpg(cropToRatio(fakePhoto, 1))!;
    expect(result.width, 300);
    expect(result.height, 300);
  });

  test('16:9 upright makes it narrower', () {
    final result = img.decodeJpg(cropToRatio(fakePhoto, 9 / 16))!;
    expect(result.width, 225);
    expect(result.height, 400);
  });

  // NEW: ROTATE
  test('4:3 held sideways becomes landscape', () {
    final result = img.decodeJpg(
      cropToRatio(fakePhoto, 3 / 4, rotateDegrees: -90),
    )!;
    expect(result.width, 400);
    expect(result.height, 300);
  });

  test('16:9 held sideways becomes wide landscape', () {
    final result = img.decodeJpg(
      cropToRatio(fakePhoto, 9 / 16, rotateDegrees: 90),
    )!;
    expect(result.width, 400);
    expect(result.height, 225);
  });

  test('upside down stays portrait', () {
    final result = img.decodeJpg(
      cropToRatio(fakePhoto, 3 / 4, rotateDegrees: 180),
    )!;
    expect(result.width, 300);
    expect(result.height, 400);
  });
}
