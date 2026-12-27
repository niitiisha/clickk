import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';

import 'lenses.dart';

class Viewfinder extends StatefulWidget {
  const Viewfinder({
    super.key,
    required this.preview,
    required this.ratio,
    required this.error,
    required this.retry,
    required this.pose,
    required this.shot,
    required this.pick,
    required this.remove,
    required this.lenses,
    required this.selected,
    required this.change,
    required this.flip,
    required this.shutter,
  });
  final Widget? preview;
  final double ratio;
  final String? error;
  final File? pose, shot;
  final List<Lens> lenses;
  final Lens? selected;
  final ValueChanged<Lens>? change;
  final VoidCallback pick, remove, retry;
  final VoidCallback? flip, shutter;

  @override
  State<Viewfinder> createState() => _ViewfinderState();
}

class _ViewfinderState extends State<Viewfinder> {
  bool grid = false, visible = true;
  double opacity = .42;

  @override
  void didUpdateWidget(Viewfinder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pose != widget.pose) visible = true;
  }

  @override
  Widget build(BuildContext context) {
    final ios = Theme.of(context).platform == TargetPlatform.iOS;
    final accent = ios ? const Color(0xffffd60a) : const Color(0xffa7d3ff);
    final pose = widget.pose;
    final shot = widget.shot;
    final frame = AspectRatio(
      aspectRatio: widget.ratio,
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.preview ?? const ColoredBox(color: Color(0xff151517)),
          if (pose != null && visible)
            Opacity(
              opacity: opacity,
              child: Image.file(pose, fit: BoxFit.contain),
            ),
          if (grid) const IgnorePointer(child: CustomPaint(painter: _Grid())),
          if (widget.preview == null)
            Center(
              child: widget.error == null
                  ? const CircularProgressIndicator.adaptive()
                  : DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.black87,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(widget.error!, textAlign: TextAlign.center),
                            TextButton(
                              onPressed: widget.retry,
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    ),
            ),
          if (widget.lenses.length > 1 && widget.preview != null)
            Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final lens in widget.lenses)
                          TextButton(
                            onPressed: widget.change == null
                                ? null
                                : () => widget.change!(lens),
                            style: TextButton.styleFrom(
                              foregroundColor: lens == widget.selected
                                  ? accent
                                  : Colors.white,
                              backgroundColor: lens == widget.selected
                                  ? Colors.white12
                                  : null,
                            ),
                            child: Text(lensLabel(lens, widget.lenses)),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final diameter = (box.maxHeight * .10).clamp(62.0, 84.0);
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Grid',
                        onPressed: () => setState(() => grid = !grid),
                        icon: Icon(
                          ios ? CupertinoIcons.grid : Icons.grid_on,
                          color: grid ? accent : Colors.white,
                        ),
                      ),
                      Expanded(
                        child: Center(
                          child: TextButton.icon(
                            onPressed: widget.pick,
                            icon: Icon(
                              ios
                                  ? CupertinoIcons.photo
                                  : Icons.add_photo_alternate_outlined,
                            ),
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.white,
                              backgroundColor: Colors.white12,
                            ),
                            label: Text(
                              pose == null ? 'Add pose' : 'Change pose',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Remove pose',
                        onPressed: pose == null ? null : widget.remove,
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ),
                Expanded(child: Center(child: frame)),
                SizedBox(
                  height: 52,
                  child: pose == null
                      ? Center(
                          child: Text(
                            'PHOTO',
                            style: TextStyle(
                              color: accent,
                              fontSize: 12,
                              letterSpacing: 1.4,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        )
                      : Row(
                          children: [
                            IconButton(
                              tooltip: visible ? 'Hide pose' : 'Show pose',
                              onPressed: () =>
                                  setState(() => visible = !visible),
                              icon: Icon(
                                visible
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                            ),
                            Expanded(
                              child: Slider.adaptive(
                                value: opacity,
                                activeColor: accent,
                                onChanged: (v) => setState(() {
                                  opacity = v;
                                  visible = true;
                                }),
                              ),
                            ),
                            SizedBox(
                              width: 54,
                              child: Text('${(opacity * 100).round()}%'),
                            ),
                          ],
                        ),
                ),
                Padding(
                  padding: EdgeInsets.only(
                    bottom: (box.maxHeight * .035).clamp(6.0, 32.0),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      SizedBox.square(
                        dimension: 52,
                        child: shot == null
                            ? const Icon(
                                Icons.photo_outlined,
                                color: Colors.white30,
                              )
                            : IconButton(
                                padding: EdgeInsets.zero,
                                tooltip: 'Last photo',
                                onPressed: () => showDialog<void>(
                                  context: context,
                                  builder: (ctx) => Dialog.fullscreen(
                                    backgroundColor: Colors.black,
                                    child: SafeArea(
                                      child: Stack(
                                        children: [
                                          Center(
                                            child: InteractiveViewer(
                                              child: Image.file(shot),
                                            ),
                                          ),
                                          CloseButton(
                                            onPressed: () => Navigator.pop(ctx),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                icon: ClipRRect(
                                  borderRadius: BorderRadius.circular(
                                    ios ? 9 : 26,
                                  ),
                                  child: Image.file(
                                    shot,
                                    width: 50,
                                    height: 50,
                                    cacheWidth: 160,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                      ),
                      SizedBox.square(
                        dimension: diameter,
                        child: IconButton(
                          tooltip: 'Take photo',
                          padding: EdgeInsets.zero,
                          onPressed: widget.shutter,
                          icon: DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white,
                                width: ios ? 4 : 2,
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(7),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: widget.shutter == null
                                      ? Colors.white24
                                      : Colors.white,
                                ),
                                child: const SizedBox.expand(),
                              ),
                            ),
                          ),
                        ),
                      ),
                      IconButton.filledTonal(
                        tooltip: 'Switch camera',
                        onPressed: widget.flip,
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white12,
                          minimumSize: const Size.square(52),
                        ),
                        icon: Icon(
                          ios
                              ? CupertinoIcons.camera_rotate_fill
                              : Icons.cameraswitch_outlined,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Grid extends CustomPainter {
  const _Grid();
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = Colors.white54
      ..strokeWidth = .6;
    for (final part in [1 / 3, 2 / 3]) {
      final x = size.width * part, y = size.height * part;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), pen);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), pen);
    }
  }

  @override
  bool shouldRepaint(_Grid oldDelegate) => false;
}
