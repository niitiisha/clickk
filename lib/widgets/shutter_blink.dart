import 'package:flutter/widgets.dart';

/// A short black hold followed by a fade. Only covers the preview.
class ShutterBlink extends StatelessWidget {
  const ShutterBlink({super.key});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 1, end: 0),
        duration: const Duration(milliseconds: 120),
        curve: const Interval(0.35, 1, curve: Curves.easeOut),
        builder: (_, opacity, child) => Opacity(opacity: opacity, child: child),
        child: const ColoredBox(color: Color(0xff000000)),
      ),
    );
  }
}
