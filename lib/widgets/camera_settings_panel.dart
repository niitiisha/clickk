import 'package:camera/camera.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'liquid_press.dart';

/// Camera yellow, used for active settings.
const kCameraYellow = Color(0xFFFFD60A);

/// Used by both the Flash tile and the camera's top bar.
IconData flashIcon(FlashMode mode) => switch (mode) {
  FlashMode.off => CupertinoIcons.bolt_slash_fill,
  FlashMode.auto => CupertinoIcons.bolt_badge_a_fill,
  FlashMode.always => CupertinoIcons.bolt_fill,
  FlashMode.torch => CupertinoIcons.lightbulb_fill,
};

String flashLabel(FlashMode mode) => switch (mode) {
  FlashMode.off => 'OFF',
  FlashMode.auto => 'AUTO',
  FlashMode.always => 'ON',
  FlashMode.torch => 'TORCH',
};

/// Displays camera settings. The camera screen owns the state.
class CameraSettingsPanel extends StatelessWidget {
  const CameraSettingsPanel({
    super.key,
    required this.flashMode,
    required this.timerSeconds,
    required this.exposure,
    required this.minExposure,
    required this.maxExposure,
    required this.aspectLabel,
    required this.showExposureSlider,
    required this.onFlashTap,
    required this.onTimerTap,
    required this.onExposureTap,
    required this.onExposureChanged,
    required this.onExposureClose,
    required this.onExposureReset,
    required this.onAspectTap,
    required this.onSettingsTap,
    required this.showGrid, // NEW: GRID
    required this.onGridTap, // NEW: GRID
  });

  final FlashMode flashMode;
  final int timerSeconds;
  final double exposure;
  final double minExposure;
  final double maxExposure;
  final String aspectLabel;
  final bool showExposureSlider;
  final bool showGrid; // NEW: GRID

  final VoidCallback onFlashTap;
  final VoidCallback onTimerTap;
  final VoidCallback onExposureTap;
  final ValueChanged<double> onExposureChanged;
  final VoidCallback onExposureClose;
  final VoidCallback onExposureReset;
  final VoidCallback onAspectTap;
  final VoidCallback onSettingsTap;
  final VoidCallback onGridTap; // NEW: GRID

  @override
  Widget build(BuildContext context) {
    final exposureText =
        '${exposure >= 0 ? '+' : ''}${exposure.toStringAsFixed(1)}';
    final canAdjustExposure = maxExposure > minExposure;

    return Container(
      padding: const EdgeInsets.fromLTRB(8, 20, 8, 16),
      decoration: BoxDecoration(
        color: const Color(0xE6262626),
        borderRadius: BorderRadius.circular(32),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Row 1: Flash · Timer · Exposure
          Row(
            children: [
              _SettingTile(
                icon: flashIcon(flashMode),
                label: 'FLASH',
                value: flashLabel(flashMode),
                active: flashMode != FlashMode.off,
                onTap: onFlashTap,
              ),
              _SettingTile(
                icon: switch (timerSeconds) {
                  3 => Icons.timer_3,
                  10 => Icons.timer_10,
                  _ => Icons.timer_outlined,
                },
                label: 'TIMER',
                value: timerSeconds == 0 ? 'OFF' : '${timerSeconds}s',
                active: timerSeconds != 0,
                onTap: onTimerTap,
              ),
              _SettingTile(
                icon: Icons.exposure,
                label: 'EXPOSURE',
                value: exposureText,
                active: showExposureSlider,
                onTap: onExposureTap,
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Row 2: Aspect · Settings · Grid
          Row(
            children: [
              _SettingTile(
                icon: Icons.aspect_ratio,
                label: 'ASPECT',
                value: aspectLabel,
                active: false,
                onTap: onAspectTap,
              ),
              _SettingTile(
                icon: CupertinoIcons.gear,
                label: 'SETTINGS',
                value: '',
                active: false,
                onTap: onSettingsTap,
              ),
              // NEW: GRID: replaces the empty third slot.
              _SettingTile(
                icon: Icons.grid_on,
                label: 'GRID',
                value: showGrid ? 'ON' : 'OFF',
                active: showGrid,
                onTap: onGridTap,
              ),
            ],
          ),

          if (showExposureSlider) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                IconButton(
                  onPressed: onExposureClose,
                  icon: const Icon(CupertinoIcons.xmark, size: 18),
                  color: Colors.white,
                  tooltip: 'Close',
                ),
                Expanded(
                  child: Slider(
                    value: canAdjustExposure
                        ? exposure.clamp(minExposure, maxExposure).toDouble()
                        : minExposure,
                    min: minExposure,
                    max: canAdjustExposure ? maxExposure : minExposure + 1,
                    onChanged: canAdjustExposure ? onExposureChanged : null,
                    activeColor: kCameraYellow,
                    inactiveColor: Colors.white24,
                  ),
                ),
                IconButton(
                  onPressed: exposure == 0 ? null : onExposureReset,
                  icon: const Icon(Icons.replay, size: 20),
                  color: Colors.white,
                  disabledColor: Colors.white38,
                  tooltip: 'Reset exposure',
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// One round button with a label and a setting value.
class _SettingTile extends StatelessWidget {
  const _SettingTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Semantics(
        button: true,
        label: value.isEmpty ? label : '$label $value',
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Column(
            children: [
              LiquidPress(
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: const BoxDecoration(
                    color: Color(0xFF3A3A3C),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icon,
                    color: active ? kCameraYellow : Colors.white,
                    size: 26,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  color: active ? kCameraYellow : Colors.white54,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
