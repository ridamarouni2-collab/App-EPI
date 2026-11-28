# Augmented reality (AR)

## What AR does — and does not do
AR **positions information that is already recorded** (pipe routes, risk zones) on the real floor. It does **not** detect anything under the concrete. Accuracy depends entirely on the alignment step and on the accuracy of the recorded routes.

## How it works
1. The user picks **at least two reference points** that already exist on the local map (columns, wall corners…) and that they can physically reach.
2. In AR (horizontal plane detection), the user taps the floor at each reference point in turn.
3. A least-squares similarity (2D Umeyama) maps local metres onto the AR floor. The **alignment error** (RMS, in cm) is shown, and above 25 cm the app asks the user to realign.
4. Overlays:
   - **orange:** estimated / suspected routes;
   - **blue:** documented;
   - **green:** physically verified;
   - **red:** open risk zones (no-drill corridors shown as both edges at ± buffer).

   Each run uses its own evidence level; rejected runs are hidden.
5. Maintenance, HSE and administrators can **place markers** on the floor; they are converted back to local coordinates and saved as reference points.

The alignment, overlay geometry and session workflow are pure Dart (`lib/core/ar/`) and covered by unit tests.

## Platform status
| Platform | Status |
|---|---|
| iOS / iPadOS (ARKit) | Implemented with `arkit_plugin` 1.5.0. **Not yet run on a device:** the development environment has no Mac / Xcode. Needs a test on an iPhone (iOS 15+, A12 or newer recommended). |
| Android (ARCore) | **Not available in this version.** All Flutter ARCore plugins (`arcore_flutter_plugin`, `ar_flutter_plugin`, `ar_flutter_plugin_2`) are unmaintained and require Dart < 3, so they cannot be installed with the current Flutter. The screen says so and links to the 2D map. Options: a native ARCore module (Kotlin platform view, Sceneform-free, using ARCore + Filament), or waiting for a maintained plugin. The overlay geometry is already platform-independent. |

## iOS setup
Add to `ios/Runner/Info.plist` (already present: `NSCameraUsageDescription`). ARKit requires a device with an A9 chip or newer; `ARWorldTrackingConfiguration` is checked at runtime.
