# First camera prototype

## Understand

A photographer needs to see a pose while framing a shot. Reviewing the prior Click implementation exposed two risks. Width-based shutter placement can clip controls on short screens. Defaulting unknown cameras to a Pro profile can display unsupported zoom stops.

## Plan

Keep the shutter within safe bounds. Fit the preview into the remaining space and put the reference in a separate layer. Use reported camera descriptions and preserve distinct cameras even when the plugin cannot classify them.

## Build

Codex (GPT-6, exact variant unverified) used the local shell, Flutter CLI and Git to inspect the reference, generate a fresh Flutter project and implement the portrait camera prototype. The iOS and Android layouts share controls with platform-specific icons and styling. Camera operations are serialized during lens changes and app lifecycle transitions. Photos stay in the app documents directory. The latest shot is accessible from the camera.

## Test and review

Flutter 3.50.4 and Dart 3.14.4. Static analysis passed after fixing two missing braces and replacing a deprecated Cupertino import. Nine tests passed, covering camera selection, unknown lens labels, unavailable cameras, access errors and the shutter and lens buttons on four iOS screen sizes and one Android size. The iOS property list passed plutil validation.

These tests use simulated camera descriptions and placeholder previews. Hardware capture, gallery import, physical lens availability, resume behavior and visual matching to the stock Camera app still need device checks. No release or automation is claimed.
