import 'package:shared_preferences/shared_preferences.dart';

import 'email_page.dart';
import '../services/google_login.dart';

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'home_screen.dart';
import 'guest_setup.dart';

const _blue = Color(0xff00a5eb);

// Earlier versions saved one completion flag per guest or signed-in profile.
bool hasCompletedSetup(SharedPreferences prefs) {
  const flag = 'guest_setup_complete_v1';
  return prefs.getKeys().any(
    (k) =>
        (k == flag || (k.startsWith('account.') && k.endsWith('.$flag'))) &&
        prefs.getBool(k) == true,
  );
}

class LaunchPoster extends StatelessWidget {
  const LaunchPoster({super.key, required this.onOpen});
  final VoidCallback onOpen;
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Open camera',
    button: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onOpen,
      child: const IgnorePointer(child: WelcomeIntro.poster()),
    ),
  );
}

class WelcomeGate extends StatefulWidget {
  const WelcomeGate({
    super.key,
    required this.user,
    this.failed = false,
    this.returning = false,
  });
  final bool returning;
  final User? user;
  final bool failed;
  @override
  State<WelcomeGate> createState() => _WelcomeGateState();
}

class _WelcomeGateState extends State<WelcomeGate> {
  late bool ready = widget.returning && widget.user == null;
  bool failed = false;
  @override
  void initState() {
    super.initState();
    if (widget.user != null)
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _start();
      });
  }

  Future<void> _start() async {
    final user = widget.user!;
    try {
      final metadata = user.userMetadata;
      final suggestion = metadata?['full_name'] ?? metadata?['name'];
      final complete = await startProfileSetup(
        context,
        suggestedName: suggestion is String ? suggestion : '',
      );
      if (!mounted) return;
      if (complete) {
        setState(() => ready = true);
      } else if (Supabase.instance.client.auth.currentUser?.id == user.id) {
        await Supabase.instance.client.auth.signOut(scope: SignOutScope.local);
      }
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ready) return const HomeScreen();
    if (widget.user != null)
      return Scaffold(
        backgroundColor: const Color(0xff020a14),
        body: Center(
          child: failed
              ? TextButton(
                  onPressed: () {
                    setState(() => failed = false);
                    _start();
                  },
                  child: const Text('Could not open profile. Retry'),
                )
              : const CircularProgressIndicator.adaptive(),
        ),
      );
    return WelcomeIntro(
      onGuest: () => setState(() => ready = true),
      onEmail: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const EmailPage()),
      ),
      onGoogle: () async {
        try {
          await signInToClick();
          return;
        } catch (_) {}
        if (context.mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Google sign-in failed. Please try again.'),
            ),
          );
      },
      failed: widget.failed,
    );
  }
}

class WelcomeIntro extends StatefulWidget {
  const WelcomeIntro.poster({super.key})
    : posterOnly = true,
      failed = false,
      onGuest = _noop,
      onEmail = _noop,
      onGoogle = _noop;
  static void _noop() {}
  final bool posterOnly;
  const WelcomeIntro({
    super.key,
    required this.onGoogle,
    required this.onEmail,
    required this.onGuest,
    this.failed = false,
  }) : posterOnly = false;
  final VoidCallback onGoogle, onEmail, onGuest;
  final bool failed;
  @override
  State<WelcomeIntro> createState() => _IntroState();
}

class _IntroState extends State<WelcomeIntro>
    with SingleTickerProviderStateMixin {
  late final motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2500),
  );
  ui.Image? art;
  bool opening = false;
  Future<void> _openGuest() async {
    if (opening) return;
    opening = true;
    try {
      if (await startProfileSetup(context) && mounted) widget.onGuest();
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open your profile. Please try again.'),
          ),
        );
    } finally {
      opening = false;
    }
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await rootBundle.load('assets/welcome/click.png');
      final image = await decodeImageFromList(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      if (!mounted) {
        image.dispose();
        return;
      }
      setState(() => art = image);
    } catch (_) {
      if (!mounted) return;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) || widget.failed) {
      motion.value = 1;
    } else if (motion.isDismissed) {
      motion.forward();
    }
  }

  @override
  void dispose() {
    motion.dispose();
    art?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xff020a14),
    body: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(-.1, -.35),
          radius: .87,
          colors: [Color(0xff092944), Color(0xff041426), Color(0xff020a14)],
        ),
      ),
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, c) {
            final w = math.min(c.maxWidth, 500.0);
            final h = math.max(c.maxHeight, 520.0);
            final scale = math.min(w / 744, (h - 205) / 1010);
            final buttonHeight = (w * .133).clamp(48.0, 60.0);
            final gap = w * .028;
            final controls =
                buttonHeight * 2 + gap * 2 + 48 + 16 + (widget.failed ? 40 : 0);
            final space = widget.posterOnly ? h * .88 : h - controls;
            final logoWidth = 570 * scale;
            final logoHeight = 276 * scale;
            final target = space * .736;
            final start = math.min(h * .45, target - 28);
            final artworkWidth = math.min(
              w * .97,
              (target - logoHeight / 2 - 6) * 680 / 550,
            );
            return Center(
              child: SingleChildScrollView(
                child: SizedBox(
                  width: w,
                  height: h,
                  child: AnimatedBuilder(
                    animation: motion,
                    builder: (context, child) {
                      final t = motion.value;
                      double part(double a, double b) =>
                          ((t - a) / (b - a)).clamp(0.0, 1.0);
                      final bounce = Curves.bounceOut.transform(part(.18, .49));
                      final y = ui.lerpDouble(start, target, bounce)!;
                      final reveal = Curves.easeOutCubic.transform(
                        part(.81, 1),
                      );
                      final flash = math
                          .pow(math.sin(math.pi * part(.46, .60)), 2)
                          .toDouble();
                      return Stack(
                        alignment: Alignment.topCenter,
                        children: [
                          if (art != null)
                            Positioned(
                              top: math.max(
                                0,
                                (target -
                                        logoHeight / 2 -
                                        artworkWidth * 550 / 680) *
                                    .36,
                              ),
                              child: CustomPaint(
                                size: Size(
                                  artworkWidth,
                                  artworkWidth * 550 / 680,
                                ),
                                painter: _WelcomeArt(art!, part(.46, .9)),
                              ),
                            ),
                          Positioned(
                            top: y - logoHeight / 2,
                            child: Opacity(
                              opacity: part(0, .15),
                              child: Semantics(
                                label: 'Click',
                                header: true,
                                child: SizedBox(
                                  key: const ValueKey('click-logo'),
                                  width: logoWidth,
                                  height: logoHeight,
                                  child: art == null
                                      ? const FittedBox(
                                          child: Text(
                                            'Click',
                                            style: TextStyle(
                                              fontStyle: FontStyle.italic,
                                            ),
                                          ),
                                        )
                                      : CustomPaint(
                                          painter: _WelcomeArt(
                                            art!,
                                            flash,
                                            logo: true,
                                          ),
                                        ),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            top: target + logoHeight / 2 + 2,
                            child: Opacity(
                              opacity: part(.68, .88),
                              child: Text(
                                'Find your pose. Take your shot.',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: scale * 28,
                                  letterSpacing: .65,
                                ),
                              ),
                            ),
                          ),
                          if (!widget.posterOnly)
                            Positioned(
                              left: w * .08,
                              right: w * .08,
                              bottom: 16,
                              child: IgnorePointer(
                                ignoring: reveal < .75,
                                child: Opacity(
                                  opacity: reveal,
                                  child: Transform.translate(
                                    offset: Offset(0, 20 * (1 - reveal)),
                                    child: child,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                    child: widget.posterOnly
                        ? null
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (widget.failed)
                                const Text(
                                  'Sign-in failed. Please try again.',
                                  textAlign: TextAlign.center,
                                ),
                              for (final google in [true, false]) ...[
                                SizedBox(
                                  height: buttonHeight,
                                  child: FilledButton(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: google
                                          ? Colors.white
                                          : _blue,
                                      foregroundColor: Colors.black,
                                    ),
                                    onPressed: google
                                        ? widget.onGoogle
                                        : widget.onEmail,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          if (!google) ...[
                                            const Icon(
                                              Icons.mail_outline_rounded,
                                              size: 19,
                                            ),
                                            const SizedBox(width: 9),
                                          ],
                                          Text(
                                            google
                                                ? 'Continue with Google'
                                                : 'Continue with email',
                                            style: TextStyle(
                                              fontSize: w * .04,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox(height: gap),
                              ],
                              SizedBox(
                                height: 48,
                                child: TextButton(
                                  onPressed: _openGuest,
                                  child: const FittedBox(
                                    child: Text(
                                      'Continue as a guest',
                                      style: TextStyle(
                                        color: Colors.white70,
                                        fontSize: 16,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ),
  );
}

// Source coordinates follow the approved illustration. Only the two art regions
// are painted. The surrounding system UI and all controls are native widgets.
class _WelcomeArt extends CustomPainter {
  const _WelcomeArt(this.image, this.progress, {this.logo = false});
  final ui.Image image;
  final double progress;
  final bool logo;
  @override
  void paint(Canvas canvas, Size size) {
    final region = logo
        ? const Rect.fromLTWH(150, 870, 570, 276)
        : const Rect.fromLTWH(95, 245, 680, 550);
    canvas.save();
    canvas.scale(size.width / region.width);
    canvas.translate(-region.left, -region.top);
    canvas.clipRect(region);
    canvas.saveLayer(region, Paint()..blendMode = BlendMode.plus);
    canvas.drawImageRect(
      image,
      region,
      region,
      Paint()
        ..filterQuality = FilterQuality.medium
        ..colorFilter = ColorFilter.matrix(
          logo
              ? const [
                  1.03,
                  0,
                  0,
                  0,
                  -9,
                  0,
                  1.16,
                  0,
                  0,
                  -40,
                  0,
                  0,
                  1.29,
                  0,
                  -67,
                  0,
                  0,
                  0,
                  1,
                  0,
                ]
              : const [
                  1,
                  0,
                  0,
                  0,
                  -10,
                  0,
                  1,
                  0,
                  0,
                  -39,
                  0,
                  0,
                  1,
                  0,
                  -65,
                  0,
                  0,
                  0,
                  1,
                  0,
                ],
        ),
    );
    if (logo) {
      const center = Offset(474, 955);
      canvas.drawCircle(
        center,
        48,
        Paint()
          ..shader = ui.Gradient.radial(center, 48, [
            Color.fromRGBO(255, 212, 139, progress),
            Colors.transparent,
          ]),
      );
      for (final angle in [0.0, math.pi / 2]) {
        canvas.save();
        canvas.translate(center.dx, center.dy);
        canvas.rotate(angle);
        canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: 92 * progress, height: 3),
          Paint()..color = Color.fromRGBO(255, 250, 221, progress),
        );
        canvas.restore();
      }
    } else if (progress < 1) {
      canvas.saveLayer(region, Paint()..blendMode = BlendMode.dstIn);
      void trace(Path path, double begin, double end, double width) {
        final portion = ((progress - begin) / (end - begin)).clamp(0.0, 1.0);
        if (portion == 0) return;
        for (final metric in path.computeMetrics()) {
          canvas.drawPath(
            metric.extractPath(0, metric.length * portion),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = width
              ..strokeCap = StrokeCap.round
              ..strokeJoin = StrokeJoin.round,
          );
        }
      }

      trace(
        Path()
          ..moveTo(165, 436)
          ..lineTo(354, 393)
          ..lineTo(385, 518)
          ..lineTo(180, 561)
          ..close()
          ..lineTo(368, 451),
        0,
        .4,
        56,
      );
      trace(
        Path()..addOval(
          Rect.fromCircle(center: const Offset(301, 494), radius: 49),
        ),
        .18,
        .48,
        83,
      );
      trace(
        Path()
          ..moveTo(356, 370)
          ..quadraticBezierTo(498, 272, 688, 305)
          ..quadraticBezierTo(780, 350, 728, 455),
        .12,
        .62,
        52,
      );
      trace(
        Path()
          ..moveTo(549, 426)
          ..lineTo(519, 540)
          ..lineTo(650, 562)
          ..lineTo(700, 424)
          ..lineTo(600, 386)
          ..lineTo(555, 510)
          ..lineTo(672, 536)
          ..lineTo(678, 441)
          ..lineTo(552, 471)
          ..lineTo(659, 513),
        .23,
        .68,
        64,
      );
      trace(
        Path()
          ..moveTo(161, 546)
          ..cubicTo(16, 762, 337, 750, 430, 676)
          ..quadraticBezierTo(533, 637, 521, 712),
        .28,
        .78,
        52,
      );
      trace(
        Path()
          ..moveTo(516, 717)
          ..cubicTo(585, 773, 655, 579, 699, 695),
        .49,
        .97,
        102,
      );
      for (final p in [
        const Offset(681, 306),
        const Offset(218, 693),
        const Offset(449, 768),
        const Offset(409, 309),
      ]) {
        trace(
          Path()
            ..moveTo(p.dx, p.dy - 22)
            ..lineTo(p.dx, p.dy + 22),
          .59,
          .91,
          50,
        );
      }
      if (progress > .85)
        canvas.drawRect(
          region,
          Paint()
            ..color = Color.fromRGBO(255, 255, 255, (progress - .85) / .15),
        );
      canvas.restore();
    }
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WelcomeArt old) =>
      old.image != image || old.progress != progress || old.logo != logo;
}
