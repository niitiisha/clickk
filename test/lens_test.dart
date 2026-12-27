import 'package:click/services/lens.dart';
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

  test('unknown newer model falls back to the latest Pro', () {
    expect(profileForModel('iPhone99,1'), kLatestProProfile);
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
