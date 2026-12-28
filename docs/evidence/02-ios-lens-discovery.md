# iOS lens discovery

Starting point was the existing Click app recorded in 01e5654. This change preserves the camera layout and updates the data used by its zoom controls.

## Problem and implementation

The model table assigned a Pro camera profile to every unknown device. Codex inspected the Flutter camera plugin and AVFoundation interfaces, then added a Swift method channel and Dart conversion logic. On supported iPhones the app opens the virtual rear camera, reads its switch points and native-resolution zoom options, and converts them to display zoom within the reported limits. The existing dial sends the selected value back in sensor units. Individual cameras remain a fallback when the combined session is unavailable.

## Verification

- The original test suite passed 22 tests. After the change, 26 tests passed. The lens tests cover unknown models, converted and deduplicated stops, single and dual cameras, clamping and invalid ranges.
- Flutter analysis matched the original findings by file, rule and message. Five warnings and 33 informational findings remain. No errors.
- Built the iOS debug app and inspected the iPhone 18 Pro simulator on iOS 27.3. The optional CLICK_LENS_DEMO=true Dart define supplies clearly labeled sample stops when no cameras are present. The sample row showed .5, 1×, 2, 4 and 8.
- No physical camera was tested. Check the displayed stops, transitions, front camera and actual saved framing on a real iPhone before treating the hardware behavior as verified.
