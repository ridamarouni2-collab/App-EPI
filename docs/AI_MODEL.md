# On-device visual analysis

## What ships today: `surface-cv` 1.0.0

`lib/core/vision/surface_cv_analyzer.dart` is classical image processing in pure Dart, with no trained weights. It runs offline on the device, in a background isolate on Android/iOS.

| Indicator | How it is measured | Score cap |
|---|---|---|
| Surface marking | Saturated colour regions, segmented per colour family. Regions over 35 % of the photo are treated as the floor colour (e.g. epoxy) and ignored. | 0.70 |
| Crack or joint | Pixels darker than the *local* background (window = 1/10 of the image) forming thin, elongated components | 0.55 |
| Possible water stain | Dark, compact, diffuse patches against a *wide* local background (window = 1/3 of the image) | 0.60 |
| Possible round cover | Hough-style circle votes, kept only if ≥ 60 % of the circumference has an edge pointing **radially** | 0.65 |

Thresholds adapt to the concrete's own texture (median absolute deviation of brightness), and the local background cancels uneven lighting.

**The scores are heuristic and not calibrated.** They rank candidates; they are not probabilities. The UI says so on every result, and the app has never been evaluated on photos from your plant. Concrete repairs, rectangular covers and visible pipe access points are **not** detected automatically; users record them as manual observations.

Nothing the analyzer produces is anything but `suspected` (or `rejected` after review), and the Firestore rules enforce this.

## Plugging in a trained model

1. **Collect labels with the app itself.** Manual observations (boxes plus indicator type) and reviews (confirmed / dismissed) in `ai_observations` form a labelled dataset of *your* floors. Export them with the images from Storage.
2. **Train** a small detector (for example a YOLO-family or SSD-MobileNet model) on the 7 `VisualIndicator` classes, and export it to TensorFlow Lite (int8 or fp16).
3. **Evaluate** it on held-out photos from sites it has not seen. Record precision and recall per class, and calibrate scores (e.g. temperature scaling) so a score of 0.6 means about 60 % of such boxes are real.
4. **Integrate:**
   - implement `VisualAnalyzer` with an `AnalyzerInfo` of `kind: trainedModel`, `calibrated: true` and a new `id`/`version`;
   - load the model from `assets/models/` with the TFLite runtime of your choice;
   - override `visualAnalyzerProvider`.

   Results keep their `method` and `method_version`, so old and new analyses can be compared, and the same photo can be analysed once per analyzer version.
5. **Update the UI wording** from "heuristic, uncalibrated" to the measured performance.

The analyzer only ever looks at the **visible surface**. Underground detection requires a different sensor, such as GPR; the data model is ready for a `gpr_survey` source type.
