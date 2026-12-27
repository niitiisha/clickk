import 'package:flutter/physics.dart'; // SpringSimulation (the jelly bounce)
import 'package:flutter/services.dart'; // HapticFeedback
import 'package:flutter/widgets.dart';

/// NEW: LIQUID: wrap any button. Press → it swells; release → it springs
/// back with a small wobble, like liquid.
class LiquidPress extends StatefulWidget {
  const LiquidPress({
    super.key,
    required this.child,
    this.enabled = true,
    this.stretch = 0.14, // How much it grows (0.14 = 14% wider)
  });

  final Widget child;
  final bool enabled; // false = no animation (for disabled buttons)
  final double stretch;

  @override
  State<LiquidPress> createState() => _LiquidPressState();
}

class _LiquidPressState extends State<LiquidPress>
    with SingleTickerProviderStateMixin {
  // "unbounded" lets the spring overshoot below 0 → the squish after release
  late final AnimationController _c = AnimationController.unbounded(
    vsync: this,
  );

  // Lower damping = more wobble. Higher stiffness = faster bounce.
  static const _spring = SpringDescription(
    mass: 1,
    stiffness: 380,
    damping: 11,
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _down(PointerDownEvent _) {
    if (!widget.enabled) return;
    HapticFeedback.selectionClick();
    _c.animateTo(
      1,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOut,
    );
  }

  void _up(PointerEvent _) {
    if (!widget.enabled) return;
    // Spring from wherever it is now back to normal size (0)
    _c.animateWith(SpringSimulation(_spring, _c.value, 0, _c.velocity));
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      // Listener only watches fingers; the button inside still gets its tap
      onPointerDown: _down,
      onPointerUp: _up,
      onPointerCancel: _up,
      child: AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (context, child) {
          final v = _c.value;
          return Transform(
            alignment: Alignment.center,
            // Wider than tall = blob-like stretch
            transform: Matrix4.diagonal3Values(
              1 + widget.stretch * v,
              1 + widget.stretch * 0.6 * v,
              1,
            ),
            child: child,
          );
        },
      ),
    );
  }
}
