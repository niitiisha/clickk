import 'package:click/widgets/camera_page_pill.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('pill tolerates overlapping page views during rebuild', (
    t,
  ) async {
    final pages = PageController(initialPage: 1);
    addTearDown(pages.dispose);
    Widget layout(int count) => MaterialApp(
      home: Material(
        child: Column(
          children: [
            for (var i = 0; i < count; i++)
              Expanded(
                child: PageView(
                  controller: pages,
                  children: const [SizedBox(), SizedBox()],
                ),
              ),
            CameraPagePill(controller: pages, onSelect: (_) {}),
          ],
        ),
      ),
    );
    await t.pumpWidget(layout(2));
    expect(pages.positions.length, 2);
    expect(t.takeException(), isNull);
    await t.pumpWidget(layout(1));
    await t.pumpAndSettle();
    expect(pages.positions.length, 1);
    pages.jumpToPage(0);
    await t.pumpAndSettle();
    expect(
      t.getCenter(find.byKey(const ValueKey('page-bubble'))).dx,
      lessThan(t.getCenter(find.byType(CameraPagePill)).dx),
    );
    expect(t.takeException(), isNull);
  });

  for (final size in [const Size(320, 568), const Size(430, 932)]) {
    testWidgets('page bubble tracks taps and swipes on $size', (t) async {
      await t.binding.setSurfaceSize(size);
      addTearDown(() => t.binding.setSurfaceSize(null));
      final pages = PageController(initialPage: 1);
      addTearDown(pages.dispose);
      await t.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: size,
              padding: const EdgeInsets.only(bottom: 34),
            ),
            child: Material(
              child: SafeArea(
                top: false,
                child: Column(
                  children: [
                    Expanded(
                      child: PageView(
                        controller: pages,
                        children: const [
                          ColoredBox(color: Colors.black),
                          ColoredBox(color: Colors.black),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: CameraPagePill(
                        controller: pages,
                        onSelect: (i) => pages.animateToPage(
                          i,
                          duration: const Duration(milliseconds: 350),
                          curve: Curves.easeInOutCubic,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final bubble = find.byKey(const ValueKey('page-bubble'));
      final start = t.getRect(bubble);
      expect(start.center.dx, closeTo(size.width / 2 + 36, 1));
      expect(start.bottom, lessThan(size.height - 34));
      await t.tap(find.byTooltip('Profile'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 175));
      expect(t.getSize(bubble).width, greaterThan(start.width));
      await t.pumpAndSettle();
      expect(t.getCenter(bubble).dx, closeTo(size.width / 2 - 36, 1));
      await t.fling(find.byType(PageView), Offset(-size.width * .7, 0), 900);
      await t.pumpAndSettle();
      expect(t.getRect(bubble), start);
      expect(t.takeException(), isNull);
    });
  }
}
