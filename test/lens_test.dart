import 'package:click/services/lens.dart';
import 'package:click/services/ios_zoom.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final pro18 = profileForModel('iPhone18,1'); // 17 Pro profile

  test('17/18 Pro has five stops and 40× max', () {
    expect([for (final s in pro18.stops) s.factor], [0.5, 1, 2, 4, 8]);
    expect(pro18.maxZoom, 40);
  });

  test('2× is a crop of the wide lens (no lens switch)', () {
    expect(lensForZoom(2, pro18), Lens.wide);
  });

  test('8× uses the 4× telephoto with 2× digital zoom', () {
    expect(lensForZoom(8, pro18), Lens.telephoto);
    expect(pro18.lensFactor(Lens.telephoto), 4);
  });

  test('13 Pro has a 3× telephoto', () {
    final p = profileForModel('iPhone14,2');
    expect([for (final s in p.stops) s.factor], [0.5, 1, 3]);
  });

  test('unknown devices do not inherit Pro zoom levels', () {
    for (final name in ['iPhone99,1', 'unknown']) {
      final p = profileForModel(name);
      expect(p.stops.map((s) => s.factor), [1]);
      expect(p.maxZoom, 1);
      expect(p.mmFor(1), isNull);
    }
  });

  test(
    'triple camera normalizes wide to 1x and switches at reported stops',
    () {
      final z = IOSZoom.fromSensor(1, 30, .5, [1, 2, 10, 4, 4, 35])!;
      expect(z.profile.stops.map((s) => s.factor), [.5, 1, 2, 5]);
      expect(z.sensorZoom(1), 2);
      expect(z.sensorZoom(.1), 1);
      expect(z.sensorZoom(50), 30);
      expect(z.profile.maxZoom, 15);
    },
  );

  test('wide and telephoto can exist without ultra wide', () {
    final p = IOSZoom.fromSensor(1, 10, 1, [1, 3])!.profile;
    expect(p.stops.map((s) => s.factor), [1, 3]);
  });

  test('single camera never invents a crop or a telephoto stop', () {
    final p = IOSZoom.fromSensor(1, 6, 1, [1])!.profile;
    expect(p.stops.single.factor, 1);
    expect(p.maxZoom, 6);
  });

  test('invalid metadata never reaches the logarithmic dial', () {
    expect(IOSZoom.fromSensor(0, 6, 1, []), isNull);
    expect(IOSZoom.fromSensor(1, 6, double.nan, []), isNull);
    expect(IOSZoom.fromSensor(1, .5, 1, []), isNull);
  });

  test('missing telephoto removes 4× and 8×', () {
    final p = pro18.onlyWith({Lens.ultraWide, Lens.wide});
    expect([for (final s in p.stops) s.factor], [0.5, 1, 2]);
    expect(p.maxZoom, 10);
  });

  test('labels look like the iPhone', () {
    expect(zoomLabel(0.5), '.5');
    expect(dialLabel(0.5), '0.5');
    expect(zoomLabel(2.43), '2.4');
  });
}
