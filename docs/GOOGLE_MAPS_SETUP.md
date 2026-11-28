# Google Maps (outdoor GPS mode)

The indoor **local mode** works without any key. The outdoor **GPS mode** uses Google Maps and needs an API key from *your* Google Cloud project. The key is **never committed**.

1. In Google Cloud Console, enable **Maps SDK for Android** and **Maps SDK for iOS**. Create an API key and **restrict** it to your app's package name / bundle id and SHA-1.
2. Android: add the key to `android/local.properties` (this file is git-ignored):
   ```
   MAPS_API_KEY=your-key
   ```
   or set the `MAPS_API_KEY` environment variable on the CI.
3. iOS: create `ios/Flutter/Secrets.xcconfig` (git-ignored):
   ```
   MAPS_API_KEY = your-key
   ```
4. Build with the feature switched on:
   ```bash
   flutter run --dart-define=GOOGLE_MAPS_ENABLED=true --dart-define-from-file=config/firebase.json
   ```

Without `GOOGLE_MAPS_ENABLED=true`, the GPS tab explains that the outdoor map is not configured; nothing else is affected.

**Status:** this mode has only been compiled. It has **not been run on a device** (no Android/iOS toolchain or key in the development environment). Test it on a phone before relying on it.
