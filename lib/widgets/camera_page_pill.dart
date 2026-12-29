import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

class CameraPagePill extends StatelessWidget {
  const CameraPagePill({
    super.key,
    required this.controller,
    required this.onSelect,
  });
  final PageController controller;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final t =
            (controller.positions.length == 1 && controller.position.hasPixels
                    ? controller.page ?? controller.initialPage.toDouble()
                    : controller.initialPage.toDouble())
                .clamp(0.0, 1.0);
        final stretch = MediaQuery.disableAnimationsOf(context)
            ? 0.0
            : math.sin(math.pi * t);
        return Container(
          width: 148,
          height: 52,
          decoration: BoxDecoration(
            color: const Color(0xff202023),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: const Color(0xff36363b)),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              // The leading edge travels faster, then the trailing edge catches up.
              Positioned(
                left: 5 + 72 * t - 14 * stretch,
                width: 64 + 28 * stretch,
                height: 42 - 6 * stretch,
                child: DecoratedBox(
                  key: const ValueKey('page-bubble'),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0xff67d5ff),
                        Color(0xff00a5eb),
                        Color(0xff0094d9),
                      ],
                      stops: [0, .46, 1],
                    ),
                    border: Border.all(color: const Color(0x70ffffff)),
                    boxShadow: const [
                      BoxShadow(color: Color(0x4000a5eb), blurRadius: 7),
                    ],
                  ),
                ),
              ),
              Row(
                textDirection: TextDirection.ltr,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (int i = 0; i < 2; i++)
                    Semantics(
                      selected: t.round() == i,
                      child: SizedBox(
                        width: 72,
                        height: 50,
                        child: IconButton(
                          tooltip: i == 0 ? 'Profile' : 'Camera',
                          onPressed: () => onSelect(i),
                          icon: Icon(
                            i == 0
                                ? CupertinoIcons.person_fill
                                : CupertinoIcons.camera_fill,
                            size: 24,
                            color: Color.lerp(
                              const Color(0xff081824),
                              Colors.white,
                              (t - i).abs(),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
