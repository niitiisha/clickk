import 'package:flutter/foundation.dart';

/// NEW: PINCH FIX: carries pinch info from the home screen to the camera.
/// scale = finger distance now ÷ finger distance when the pinch started.
class PinchBus extends ChangeNotifier {
  bool active = false;
  double scale = 1.0;

  void start() {
    active = true;
    scale = 1.0;
    notifyListeners();
  }

  void update(double value) {
    scale = value;
    notifyListeners();
  }

  void end() {
    active = false;
    notifyListeners();
  }
}
