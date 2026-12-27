import 'dart:io'; // Gives us the File class (the chosen gallery image)

import 'package:flutter/foundation.dart'; // Gives us ChangeNotifier

/// The frame shapes the user can pick, like the iPhone camera.
/// aspectRatio = width ÷ height (portrait, so width is the smaller side)
enum FrameRatio {
  fourByThree('4:3', 3 / 4), // CHANGED: iPhone calls this "4:3"
  square('1:1', 1), // CHANGED: added back
  sixteenByNine(
    '16:9',
    9 / 16,
  ); // CHANGED: label is 16:9, like the iPhone // CHANGED: "Full" removed

  const FrameRatio(this.label, this.aspectRatio);

  final String label;
  final double aspectRatio; // CHANGED: no longer nullable (no "Full" option)
}

/// Holds everything about the pose overlay.
/// When something changes, notifyListeners() tells the UI to rebuild.
class OverlayProvider extends ChangeNotifier {
  File? _referenceImage; // The chosen pose image (null = none chosen yet)
  double _opacity = 0.5; // 0.0 = invisible, 1.0 = fully solid
  bool _showOverlay = true; // Eye button: show or hide the overlay
  FrameRatio _frameRatio = FrameRatio.fourByThree; // CHANGED: new default name

  File? get referenceImage => _referenceImage;
  double get opacity => _opacity;
  bool get showOverlay => _showOverlay;
  FrameRatio get frameRatio => _frameRatio;
  bool get hasReference => _referenceImage != null;

  void setReferenceImage(File image) {
    _referenceImage = image;
    _showOverlay = true;
    notifyListeners();
  }

  void clearReferenceImage() {
    _referenceImage = null;
    notifyListeners();
  }

  void setOpacity(double value) {
    _opacity = value.clamp(0.0, 1.0).toDouble();
    notifyListeners();
  }

  void toggleOverlay() {
    _showOverlay = !_showOverlay;
    notifyListeners();
  }

  void setFrameRatio(FrameRatio ratio) {
    _frameRatio = ratio;
    notifyListeners();
  }

  /// Ratio button: 4:3 → 1:1 → 9:16 → back to 4:3
  void cycleFrameRatio() {
    final options = FrameRatio.values;
    final nextIndex = (_frameRatio.index + 1) % options.length;
    _frameRatio = options[nextIndex];
    notifyListeners();
  }
}
