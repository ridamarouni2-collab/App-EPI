# UNDERGROUND SCAN AI

Flutter app (Android & iOS) that helps industrial maintenance and HSE teams **investigate, document, map and manage underground water pipelines** (PVC, PEHD, PPR) beneath concrete factory floors.

> **Physical limitation, stated up front:** a smartphone camera, GPS, AR or AI **cannot see through concrete**. The app never claims to detect buried pipes. Every piece of information is classified by evidence level:
>
> | Status | Meaning | Colour |
> |---|---|---|
> | `suspected` | AI or visual hypothesis, not confirmed | orange |
> | `documented` | imported from engineering drawings | blue |
> | `physically_verified` | confirmed on site (excavation, inspection camera, GPR…) | green |
> | `rejected` | investigated and ruled out | grey |

## Status: Phase 7 complete (PDF reports, performance, store preparation)

### Phase 7

| Done in Phase 7 | Notes |
|---|---|
| PDF reports | Generated on the device for a chosen period, in the app language: **French, or Arabic laid out right-to-left** (embedded Noto fonts, Latin words such as pipe ids kept readable inside Arabic text). Contents: company, site, reference `RPT-…`, inspector, date and period; red drilling warning and evidence disclaimer; summary counts; **vector map** of the networks, coloured run by run by evidence level, with risk zones and reference points; networks table (material, diameter, length, source, verification status, depth **only when documented**); scan sessions with GPS; AI observations with analyzer version, score and review status, plus the note that scores are uncalibrated; risk zones; corrective actions; photos with their annotations, capture time, GPS and SHA-256 (at most 40, the rest listed by hash); **signature boxes** for inspector, HSE and maintenance (blank fields to sign on the printed copy, not an electronic signature). |
| Report records | Each PDF is stored write-once in Storage with its SHA-256, linked to a `reports` record and an `inspections` record (status completed), and both writes are audited. Reports are listed per site and can be reopened or shared (system share sheet / print). |
| Performance | **320 px thumbnails** are made in a background isolate at upload, and lists load them instead of the full photo. Photos placed in a PDF are downscaled to 900 px. |
| Upload queue that survives closing the app | A capture is written to the device (`pending_uploads/`) **before** it is uploaded, with its original capture time and GPS fix. If the upload fails or the app is closed, the dashboard shows "N captures pending" with *Send now*; the message says how many were sent. A file the app rejects as unsupported is removed from the queue (it could never succeed); anything else that fails stays queued for the next attempt. |
| Store preparation | App icons for Android, iOS and web, generated from the in-app logo (`tool/generate_icons_test.dart`). Release signing read from a git-ignored `android/key.properties` (template provided). **`REQUIRE_FIREBASE=true` guard**: a store build without a working Firebase configuration shows a blocking bilingual error and never falls back to demo mode. Version 0.7.0+7. Deployment guide: **[docs/DEPLOYMENT.md](docs/DEPLOYMENT.md)**. |
| CI | `.github/workflows/ci.yml`: analyze and Flutter tests, then the security-rules and Cloud Functions tests on the Firebase emulators. |


### Phase 6

| Done in Phase 6 | Notes |
|---|---|
| Risk zones | Polygon drawn on the map, or **no-drill corridor of ± N m** generated from a network's route (route frozen at creation). Type (drilling prohibited / underground utility), level (low → critical), active / lifted. Red overlays on the map, darker by level. |
| Drilling check | Tap a planned drilling point. Inside an open zone, or within 2 m of any recorded route (rejected excluded), the app shows the red **"AVERTISSEMENT : Réseau enterré possible. Ne pas percer avant vérification et autorisation."** It **never says "safe"**: a clear result states that recorded routes are incomplete or estimated and that verification and authorisation remain mandatory. |
| Corrective actions | Title, description, responsible person (free name, or "me"), deadline, linked zone. Workflow: to do → in progress → done → **validated (HSE/admin only, signed and commented)**, or cancelled. Overdue actions are flagged; tabs and filters. |
| Inspection comments | Append-only log on each zone, with author and time. The server refuses to remove entries. |
| AR (ARKit, iOS) | Align with ≥ 2 reference points tapped on the floor (least-squares fit, **error shown in cm**, re-alignment asked above 25 cm). Routes shown as tubes: **orange** estimated, **blue** documented, **green** verified, **red** risk zones; each run uses its own evidence level. Markers placed in AR are saved as reference points. **Not run on an iPhone yet** (no Mac here). See **[docs/AR.md](docs/AR.md)**. |
| AR on Android | **Not available**: no maintained ARCore plugin works with current Flutter (all require Dart < 3). The screen says so and links to the 2D map. The overlay geometry is platform-independent, ready for a native ARCore module. |
| Android build | The app now **compiles to an APK** (Android SDK 36, min SDK 24), and the permissions, label and empty Maps-key slot were checked in the compiled manifest. **Not yet run on a phone.** |

### Phase 5

| Done in Phase 5 | Notes |
|---|---|
| Indoor local map | Grid in metres from the site's reference origin. Pan and zoom, metre labels. Status colours: **orange** suspected, **blue** documented, **green** physically verified, **grey dashed** rejected. The canvas stays fixed while you draw (it grows only when content goes past its edge), and panels float over it, so the map never moves under your finger. |
| Pipe networks | Pipe id, material (PVC / PEHD / PPR / other / unknown), diameter, named start and end points, comments, attached site photos. Source and verification status with the evidence rules applied live: **depth only from a drawing, field verification or GPR, plus a mandatory reference**; AI hypotheses never confirmed. Inspectors can only choose suspected / rejected. |
| Route drawing | Tap to add vertices (0.1 m snapping), undo, live length and coordinates. Routes can be redrawn later. |
| Per-segment evidence | Select one run of a route and give it its own source, status and depth, e.g. one trench proves 6 m while the rest stays suspected. Segments no longer matching a redrawn route are flagged as detached, never silently lost. |
| Reference points | Named landmarks (columns, valves…) placed on the grid by maintenance / HSE / admin. |
| Engineering drawings | Import a JPEG/PNG plan (number, revision; size, SHA-256, write-once storage). **Calibrate** it from two points with known local coordinates: scale and rotation are solved exactly and shown before saving. The plan is drawn under the network at true scale. PDF plans must be exported to an image first. |
| GPS (outdoor) mode | Google Maps polylines and tap-to-draw, plus "add my GPS position" as a vertex. Requires your own API key (**[docs/GOOGLE_MAPS_SETUP.md](docs/GOOGLE_MAPS_SETUP.md)**); without it the tab explains why it is unavailable. **Compiled but not run on a device here.** |
| Network list | Filters by status and material; length, diameter, source and documented depth; opens the network on the map. |
| Dashboard | "Suspected locations" = suspected networks + suspected segments; "Verified networks" = physically verified networks. |

### Phase 4

| Done in Phase 4 | Notes |
|---|---|
| On-device analyzer `surface-cv` | Pure Dart, offline, runs in a background isolate. It proposes **painted markings, cracks/joints, possible water stains and possible round covers**. Scores are heuristic and capped (≤ 0.70), and labelled "non calibrés" in the UI. See **[docs/AI_MODEL.md](docs/AI_MODEL.md)**. |
| Analysis workflow | From a photo, run the analysis and review the candidate boxes; nothing is saved until the user keeps them. Saved results are `suspected`, keep the analyzer id/version, and copy the photo's GPS and capture time. Re-running the same version on the same photo is blocked. "No finding" is explicitly *not* "no network". |
| Manual observations | All 7 indicator types (cover, manhole, concrete repair, crack, water stain, pipe access point, marking) by drawing a box, with no AI score. |
| Review | Maintenance, HSE or administrators confirm the **visual sign** or dismiss it (dismissed becomes `rejected`). Confirming a sign never confirms a pipe. |
| AI module screen | Every observation of the site: indicator, score or "manual", description, date/time, GPS, recommended inspection action, review status. Filters by indicator and review status. |
| Server rules | `ai_observations` can only be `suspected` or `rejected`. Automatic results need a 0..1 score and the `ai_hypothesis` source; manual ones have no score. Reviews change review fields only. |
| Plug-in point for a trained model | `VisualAnalyzer` interface plus a data-collection, training and evaluation guide. The app's own manual observations and reviews become the labelled dataset. |

### Phase 3

| Done in Phase 3 | Notes |
|---|---|
| Sites | Admin creates sites (name, company, address, local-coordinate origin, optional GPS). The active site is remembered on the device. Demo mode has one sandbox site, labelled DEMO. |
| Scan sessions | Started from the Scanner module. Each has a reference `SCAN-yyyyMMdd-HHmmss`, the inspected area, notes, and a GPS position *only if a fix is obtained*. Otherwise the reason is shown (permission, service off, indoor timeout). The creator or HSE/admin closes it. |
| Camera scanner | Rear camera, photo, video (capped at 60 s), flash/torch when the hardware has one (no torch never blocks capture), gallery import. On-screen reminder that the camera documents the **visible surface** only. |
| Uploads | A background queue with status per item. Bytes stay in memory until stored, so failed uploads can be retried. Each photo or video is stamped with its timestamp, GPS (if available) and SHA-256. The file type is detected from the file's own bytes, not its name. |
| Provenance | Camera captures and gallery imports are labelled. Imports never get the phone's *current* position. Capture time, source and position cannot be changed afterwards (enforced by the server rules). |
| Manual annotations | Freehand, arrow, circle and text label in 5 colors, with undo and clear. Stored as a separate vector layer with normalized coordinates, so **the original photo and its hash never change**. Limited to 100 per photo; asks before discarding unsaved edits. |
| History | Per site: search (reference, area, notes, inspector), status / period / "my sessions" filters, media count and GPS presence. Session detail with media grid, photo viewer (zoom, annotation layer on/off, metadata, SHA-256) and video playback. |
| Platform permissions | Camera, microphone, location and photo library, with explanations in French for iOS. |

### Phase 2

| Done in Phase 2 | Notes |
|---|---|
| Firebase integration (Auth, Firestore, Storage, Functions) | Turned on by build-time config (`--dart-define-from-file`), so no keys are in the repo. Without config the app stays in labelled demo mode. See **[docs/FIREBASE_SETUP.md](docs/FIREBASE_SETUP.md)**. |
| Data models for all 10 collections | `users`, `sites`, `scan_sessions`, `scan_images`, `pipe_networks`, `pipe_segments`, `risk_zones`, `inspections`, `corrective_actions`, `reports` (+ `audit_logs`). Every record has id, `site_id`, `created_at/by`, `updated_at/by`. |
| Authentication with roles | Role comes from a Firebase **custom claim**, set only by Cloud Functions. Accounts without a role are *pending activation*. Password reset does not reveal whether an account exists. |
| Mandatory audit trail | Each write and its audit entry are committed **atomically**, and the security rules **reject** writes without a fresh, matching entry. Entries can't be edited or deleted. Updates use optimistic concurrency. |
| Evidence rules enforced twice (app + server) | A known depth needs a validated source (drawing / field verification / GPR) **and** a reference. An AI hypothesis can only ever be `suspected` or `rejected`. Inspectors can't confirm networks. |
| Secure image storage | Path `sites/{site}/scan_sessions/{session}/…`. Files are write-once, type- and size-checked, attributed to the uploader, and carry a SHA-256 hash. If the record write fails, the uploaded file is removed. |
| User access management | Admin screen for roles and enabling/disabling accounts, backed by callable Cloud Functions (admin check, self-lockout protection, audited). Plus a bootstrap script for the first administrator. |
| Dashboard on real data | Firestore count queries plus an activity feed built from the audit trail. Demo data is never mixed with real data. |
| Deep links | Opening a link restores the session first, then the requested page, with a back stack. |

### Phase 1

| Done in Phase 1 | Notes |
|---|---|
| Project initialisation (Android, iOS, web for previews) | Flutter 3.50.1 / Dart 3.14 |
| Industrial theme, light + dark | Navy `#10243B`, green `#20A66A`, orange `#F39C12`, red `#D93636`, background `#F2F5F8` |
| French + Arabic localisation, full RTL | ARB files in `lib/l10n/`, switchable before and after login |
| Animated splash screen | Restores the session, then routes to login or dashboard |
| Login screen with validation and loading/error states | **Local demo auth** until Firebase arrives in Phase 2 (see below) |
| Forgot-password screen | In demo mode it says plainly that the feature needs Firebase. It does not pretend an e-mail was sent. |
| Dashboard | Indicators, HSE drilling warning, evidence-level legend, module grid, recent activities |
| Settings | Language, theme, demo-data toggle, sign-out with confirmation |
| Route guard | Protected routes redirect to login |

### Honesty rules applied in the code
- **No fake buttons.** Modules not built yet (Scanner, AI, Map, AR, HSE, History, Reports) appear on the dashboard **disabled** and labelled with their planned phase.
- **No fake data by default.** The dashboard shows real values, which are zero today. Sample data appears only when *Settings → Demo data* is switched on, and then every item carries a DEMO badge and banner. All demo references start with `DEMO-`.
- **Demo authentication is labelled.** `LocalDemoAuthRepository` holds 4 public demo accounts (one per role, shared password `Demo@2026`) and the login screen says so. It gives access to local demo content only. Phase 2 replaces it with Firebase behind the same `AuthRepository` interface.

| Demo account | Role |
|---|---|
| `admin@demo.local` | Administrator |
| `maintenance@demo.local` | Maintenance |
| `hse@demo.local` | HSE |
| `inspecteur@demo.local` | Inspector |

## Screenshots

| Splash | Login (FR) | Dashboard, demo data (FR) | Dashboard (AR, RTL) | Dark | Login (AR, dark) |
|---|---|---|---|---|---|
| ![](docs/screenshots/1_splash.png) | ![](docs/screenshots/2_login_fr.png) | ![](docs/screenshots/4_dashboard_demo_fr.png) | ![](docs/screenshots/5_dashboard_demo_ar.png) | ![](docs/screenshots/6_dashboard_dark.png) | ![](docs/screenshots/7_login_ar_dark.png) |

User management (demo mode, read-only): ![](docs/screenshots/8_user_management.png)

Phase 3, recorded in Chromium with a fake camera feed and a simulated GPS position:

| Capture | History | Session | Photo + annotations |
|---|---|---|---|
| ![](docs/screenshots/9_capture.png) | ![](docs/screenshots/10_history.png) | ![](docs/screenshots/11_session.png) | ![](docs/screenshots/12_viewer_annotations.png) |

Phase 4, analysis of the browser's synthetic camera frame. The uniform green "floor" is correctly *not* reported as a marking, and the result states that no finding does not mean no network:

![](docs/screenshots/13_ai_analysis.png)

Phase 5, recorded in Chromium. A route drawn by tapping with named start and end points, a reference point, run 2 selected; and the network form, with depth locked for a visual observation:

| Network map | Network form |
|---|---|
| ![](docs/screenshots/14_network_map.png) | ![](docs/screenshots/15_network_form.png) |

Phase 6, drilling check in Chromium. Inside a no-drill zone, and far from anything (never "safe"):

| Inside a zone | Nothing recorded |
|---|---|
| ![](docs/screenshots/16_drill_warning.png) | ![](docs/screenshots/17_drill_clear.png) |

Phase 7, a generated report (sample data from the test fixture): first page in French, and the map page in Arabic (RTL):

| Report (FR) | Report (AR) |
|---|---|
| ![](docs/screenshots/18_report_fr.png) | ![](docs/screenshots/19_report_ar.png) |

## Architecture

The code is organised by feature, with layers inside each feature: **presentation → application (Riverpod state) → repositories (interfaces) → models**. The UI never talks to a backend directly. It depends on repository interfaces, so Firebase (Phase 2) and later a GPR device integration can be plugged in without touching the screens.

```
lib/
  main.dart                    # bootstraps SharedPreferences + ProviderScope
  app/
    app.dart                   # MaterialApp.router, themes, locales
    routes.dart                # go_router + auth redirect guard
    theme.dart                 # AppColors, light/dark ThemeData
  core/
    backend/                   # demo vs Firebase selection, repository providers
    config/                    # Firebase options from build-time defines
    constants/                 # app-wide constants
    services/                  # PreferencesService (local settings)
    utils/                     # validators, l10n extensions
    widgets/                   # AppLogo, NoticeBanner, Pill/DemoBadge, LanguageSwitcher
    demo/                      # DEMO data (opt-in, flagged)
  models/                      # AppUser/UserRole, VerificationStatus, DashboardSnapshot
  repositories/                # Auth (demo/Firebase), generic RecordRepository (Firestore/in-memory),
                               # media storage + service, dashboard, user admin
functions/                     # Cloud Functions (TypeScript): roles, account status, profiles
firestore.rules, storage.rules # server-side security (tested in test_rules/)
  features/
    authentication/            # splash, login, forgot password, auth providers
    dashboard/                 # dashboard screen + widgets, providers
    settings/                  # settings, user management (admin)
    sites/                     # site list / creation, active-site selection
    scanner/                   # session service, capture queue, camera, viewer, annotation editor
    history/                   # session history with search & filters
    ai_analysis/               # analysis service, per-photo analysis, observations list & review
    network_map/               # network service, local map canvas, GPS map, forms, calibration, list
    hse_risk/                  # zones, drilling check, corrective actions, zone log
    ar_visualization/          # AR screen + ARKit view
  core/ar/                     # alignment, overlay scene, session (pure Dart)
  core/vision/                 # VisualAnalyzer interface + surface-cv analyzer
    scanner/ ai_analysis/ network_map/ ar_visualization/
    hse_risk/ history/ reports/   # added in later phases
  l10n/                        # app_fr.arb (template), app_ar.arb + generated code
```

**Tech choices:**
- `flutter_riverpod` 3 for state and dependency injection; repositories are swapped through provider overrides.
- `go_router` for declarative routing with an auth redirect.
- `shared_preferences` for local, non-sensitive settings.
- `intl` + `flutter gen-l10n` for localisation.
- `material_ui`, Flutter's Material package. `package:flutter/material.dart` is deprecated since Flutter 3.47.

## Roadmap

| Phase | Scope |
|---|---|
| **1** ✅ | Project setup, theme, splash, login, dashboard, FR/AR, settings |
| **2** ✅ | Firebase project setup (`flutterfire configure`), Firebase Auth + roles (custom claims), Firestore models for every collection (`users`, `sites`, `scan_sessions`, `scan_images`, `pipe_networks`, `pipe_segments`, `risk_zones`, `inspections`, `corrective_actions`, `reports`) with id / created_at / created_by / updated_at / site_id, security rules, Storage, audit trail |
| **3** ✅ | Camera scanner (photo, video, flashlight), scan sessions, GPS + timestamp, manual image annotation, history, sites |
| **4** ✅ | On-device visual analysis of surface evidence (heuristic analyzer + manual observations + review); results stored as `suspected` only. Trained-model plug-in documented. |
| **5** ✅ | Local-grid network map with reference points and calibrated drawings, route drawing, per-segment evidence, GPS mode via Google Maps (key required) |
| **6** ✅ | HSE module (zones, corridors, drilling check, corrective actions, inspection log); AR on iOS (ARKit), Android AR pending a maintained ARCore plugin |
| **7** ✅ | PDF reports with signature fields, persistent upload queue and thumbnails, icons, release signing, demo-mode guard, deployment guide, CI |
| Next | GPR integration: import of survey files as `gpr_survey` evidence through the existing source / depth-reference model |

## Development

```bash
flutter pub get
flutter analyze                     # expected: No issues found
flutter test                        # 163 unit + widget tests
flutter build apk --debug           # Android build (needs the Android SDK)
flutter test tool/generate_icons_test.dart   # regenerate app icons from the logo
# store builds: see docs/DEPLOYMENT.md (always with --dart-define=REQUIRE_FIREBASE=true)
flutter run                         # demo mode
flutter run --dart-define-from-file=config/firebase.json   # Firebase mode

# Server side (Java 21 + Node 22, uses the Firebase emulators, no cloud project needed)
(cd test_rules && npm ci && npm test)   # 42 Firestore + Storage security-rules tests
(cd functions && npm ci && npm test)    # 7 Cloud Functions integration tests
```

| Suite | What it covers |
|---|---|
| Flutter (163) | Phase 7: report PDF in French and Arabic (valid file, size bound, long tables over several pages), generate → store → list → reopen flow, persistent queue (file store round trip, corrupt entries skipped, failed capture kept and resent with its original time and GPS), thumbnails, pending-uploads banner, configuration-error screen. Phase 6: point-in-polygon / corridor, drilling check (boundaries, closed zones, rejected routes, 2 m threshold), zone log, action workflow and overdue; AR alignment (exact, handedness, noisy least squares, inverse, degenerate cases), cylinder transforms, scene colours and corridor edges, AR session steps; HSE UI flows (corridor from network, drilling warning and "never safe" notice, polygon zone, action, comment, validation, role limits), AR screen on unsupported platforms. Phase 5: geometry (lengths, haversine, exact drawing calibration incl. rotation and the y-flip, canvas matrix = calibration ∘ frame), hit testing, segment evidence inheritance / override / detachment, drawing import, map UI flow (form rules, route drawing, segment proof, list), inspector limits, calibration UI, reference point by keyboard, GPS-mode notice, Arabic small screen. Phase 4: analyzer on synthetic photos (no false positives on plain or unevenly lit concrete; markings incl. on an epoxy floor, cracks, stains, circles; score caps; resolution independence; unreadable images), observation invariants, save/review service, analysis UI flow, manual observation, review permissions. Phase 3: full scan flow (site → session → capture screen → history → detail → viewer → annotation → close), capture queue (GPS / no GPS / gallery / rejected file / retry), file-type detection, history filters, sites, Arabic small screen. Models and evidence rules. A shared repository contract run against **both** Firestore (fake) and the in-memory demo store (metadata, audit, concurrency, validation, deletion). Firebase auth (claims, pending accounts, error mapping, no account enumeration). Dashboard counts. Media upload and cleanup. UI flows in demo and Firebase mode, RTL, small screens, deep links. |
| Security rules (42) | Phase 7: reports must point to a PDF of their own site with a valid hash and stay immutable; report files write-once, PDF only, own site; thumbnail paths inside the site and fixed after capture. Phase 6: zone geometry and drilling flag validated, append-only log, frozen geometry, HSE/admin only. Phase 5: reference points and drawings limited to documentation roles, drawing file immutable, drawing upload type and write-once. Phase 4: hypotheses can never be documented or verified, score/manual consistency, review by allowed roles only. Phase 3: who may annotate and close sessions, annotation limits, fixed provenance. |
| (Phase 2) | Run on the real rules engine (emulator): role permissions, mandatory and immutable audit entries, metadata spoofing, evidence rules, write-once media, closed collections. |
| Cloud Functions (7) | Role assignment and claims, non-admin refusal, input validation, self-lockout, enabling/disabling accounts, audit entries, profile created on sign-up. |
