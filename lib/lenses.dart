import 'package:camera/camera.dart';

typedef Lens = CameraDescription;

Lens? preferred(Iterable<Lens> cameras) {
  final list = cameras.toList();
  for (final direction in [
    CameraLensDirection.back,
    CameraLensDirection.front,
    CameraLensDirection.external,
  ]) {
    final group = list.where((c) => c.lensDirection == direction);
    if (group.isNotEmpty) {
      return group.firstWhere(
        (c) => c.lensType == CameraLensType.wide,
        orElse: () => group.first,
      );
    }
  }
  return null;
}

// A physical lens type alone doesn't tell us the optical magnification.
String lensLabel(Lens camera, List<Lens> group) {
  final name = switch (camera.lensType) {
    CameraLensType.wide => 'Wide',
    CameraLensType.ultraWide => 'Ultra',
    CameraLensType.telephoto => 'Tele',
    CameraLensType.unknown => 'Lens',
  };
  final same = group.where((c) => c.lensType == camera.lensType).toList();
  return same.length > 1 ? '$name ${same.indexOf(camera) + 1}' : name;
}
