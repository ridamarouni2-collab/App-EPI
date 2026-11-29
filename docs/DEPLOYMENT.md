# Deployment (Play Store / App Store)

This guide takes the app from the repository to a store build connected to your company's Firebase project. Do **[FIREBASE_SETUP.md](FIREBASE_SETUP.md)** first.

> A store build must always be compiled with `--dart-define=REQUIRE_FIREBASE=true`. Without a Firebase configuration, or if Firebase fails to start, the app then shows a blocking **"Configuration manquante / إعدادات مفقودة"** screen instead of quietly running in demo mode.

## 1. Versioning
`pubspec.yaml` → `version: X.Y.Z+N`. `X.Y.Z` is the version users see; `N` is the build number and must increase for every upload to either store. Update `AppConstants.appVersion` (shown in Settings) to match.

## 2. Production Firebase
1. Use a dedicated production project, never the emulator project `demo-underground-scan`.
2. Deploy rules, indexes and functions from a clean checkout:
   ```bash
   firebase use <prod-project>
   (cd functions && npm ci)
   firebase deploy --only firestore:rules,firestore:indexes,storage,functions
   ```
3. Create the first administrator with the bootstrap script, then delete the service-account key.
4. Restrict the API keys in Google Cloud Console → APIs & Services → Credentials:
   - Android key: Android apps only, with your package name and **release** SHA-1;
   - iOS key: your bundle ID only.

   The Firebase keys in the app are identifiers, not secrets. Security comes from the rules, but the restriction stops quota abuse.
5. Recommended: enable **App Check** (Play Integrity / App Attest) and enforce it on Firestore, Storage and Functions once every installed build sends tokens.

## 3. Android (Play Store)
### Signing key (once)
```bash
keytool -genkey -v -keystore /secure/path/upload-keystore.jks \
  -keyalg RSA -keysize 2048 -validity 10000 -alias upload
cp android/key.properties.example android/key.properties   # git-ignored
# fill in storeFile, storePassword, keyAlias, keyPassword
```
Keep the keystore and passwords in your password manager or a secrets vault. **Never commit them** (`.gitignore` already excludes `key.properties`, `*.jks` and `*.keystore`). With Play App Signing, this is only the *upload* key; Google holds the app signing key.

Without `android/key.properties`, release builds are signed with the debug key. They install for testing, but the Play Console rejects them.

### Build
```bash
flutter build appbundle --release \
  --dart-define-from-file=config/firebase.json \
  --dart-define=REQUIRE_FIREBASE=true \
  --dart-define=MAPS_API_KEY=...        # optional, see GOOGLE_MAPS_SETUP.md
# → build/app/outputs/bundle/release/app-release.aab
```
Add the **release and Play signing SHA-1** fingerprints to the Firebase Android app and the Maps key restriction.

### Play Console checklist
- App icon 512×512: `docs/store/icon-512.png`.
- Feature graphic (1024×500) and phone screenshots: take them from a real device. `docs/screenshots/` shows the layouts, but those are captures of the demo build.
- **Data safety**:
  - collected: email, name, precise location (scan GPS, only when the user captures), photos and videos, all linked to the work account and used for app functionality;
  - nothing is shared with third parties; data is encrypted in transit;
  - account deletion is done by an administrator.
- Privacy policy URL: required (camera and location).
- Content rating questionnaire; target audience: adults / professional use.
- Distribution: internal testing track first. For company-only distribution, consider **Managed Google Play** (private app).

## 4. iOS (App Store) — needs a Mac with Xcode
1. Open `ios/Runner.xcworkspace`, set the **Team**, and keep the bundle ID `com.undergroundscan.undergroundScanAi` (or change it everywhere, including in Firebase).
2. Check the usage descriptions in `ios/Runner/Info.plist` (camera, microphone, location, photo library), which are already written in French.
3. Build:
   ```bash
   flutter build ipa --release \
     --dart-define-from-file=config/firebase.json \
     --dart-define=REQUIRE_FIREBASE=true
   ```
   Upload `build/ios/ipa/*.ipa` with Transporter or Xcode Organizer.
4. App Store Connect:
   - icon (already in `AppIcon.appiconset`, opaque 1024 px);
   - screenshots from a real iPhone;
   - App Privacy answers: same as the Play data-safety list;
   - privacy policy URL.

   For company-only distribution, use **Apple Business Manager (Custom App)** or the Enterprise program.
5. **AR has never run on a physical iPhone** in this project's development environment. Test it on a device (see [AR.md](AR.md)) before release.

## 5. Before each release
- [ ] `flutter analyze` clean, `flutter test` green
- [ ] `cd test_rules && npm test` (security rules) and `cd functions && npm test` green
- [ ] Rules and functions deployed to production *before* the app version that needs them
- [ ] Build number incremented
- [ ] Smoke test on a real device in each role (admin, maintenance, HSE, inspector):
  - sign in;
  - photo capture with GPS;
  - leave the app with an upload pending, reopen it and send;
  - AI analysis;
  - draw a network;
  - drilling check;
  - generate and open a PDF report.

## Regenerating icons
The icons are drawn from the in-app logo (`LogoPainter`):
```bash
flutter test tool/generate_icons_test.dart
```
