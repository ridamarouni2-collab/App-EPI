import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Firebase options injected at build time with
/// `--dart-define-from-file=config/firebase.json` (git-ignored), so no
/// project identifiers or API keys are committed to the repository.
///
/// When the values are absent, the app runs in local demo mode.
class FirebaseConfig {
  const FirebaseConfig._();

  static const _projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const _messagingSenderId = String.fromEnvironment(
    'FIREBASE_MESSAGING_SENDER_ID',
  );
  static const _storageBucket = String.fromEnvironment(
    'FIREBASE_STORAGE_BUCKET',
  );
  static const _androidApiKey = String.fromEnvironment(
    'FIREBASE_ANDROID_API_KEY',
  );
  static const _androidAppId = String.fromEnvironment(
    'FIREBASE_ANDROID_APP_ID',
  );
  static const _iosApiKey = String.fromEnvironment('FIREBASE_IOS_API_KEY');
  static const _iosAppId = String.fromEnvironment('FIREBASE_IOS_APP_ID');
  static const _iosBundleId = String.fromEnvironment('FIREBASE_IOS_BUNDLE_ID');
  static const _webApiKey = String.fromEnvironment('FIREBASE_WEB_API_KEY');
  static const _webAppId = String.fromEnvironment('FIREBASE_WEB_APP_ID');
  static const _authDomain = String.fromEnvironment('FIREBASE_AUTH_DOMAIN');

  /// Host of the local Firebase Emulator Suite (e.g. `10.0.2.2` from an
  /// Android emulator); empty to use the real project.
  static const emulatorHost = String.fromEnvironment('FIREBASE_EMULATOR_HOST');

  /// Store builds set this: the app then refuses to start without a
  /// Firebase configuration instead of falling back to demo mode.
  static const requireFirebase = bool.fromEnvironment('REQUIRE_FIREBASE');

  /// Cloud Functions region (must match `functions/src/index.ts`).
  static const functionsRegion = String.fromEnvironment(
    'FIREBASE_FUNCTIONS_REGION',
    defaultValue: 'europe-west1',
  );

  /// Options for the current platform, or null when not configured.
  static FirebaseOptions? get currentPlatform {
    if (_projectId.isEmpty || _messagingSenderId.isEmpty) return null;
    final (apiKey, appId) = kIsWeb
        ? (_webApiKey, _webAppId)
        : switch (defaultTargetPlatform) {
            TargetPlatform.android => (_androidApiKey, _androidAppId),
            TargetPlatform.iOS => (_iosApiKey, _iosAppId),
            _ => ('', ''),
          };
    if (apiKey.isEmpty || appId.isEmpty) return null;
    return FirebaseOptions(
      apiKey: apiKey,
      appId: appId,
      messagingSenderId: _messagingSenderId,
      projectId: _projectId,
      storageBucket: _storageBucket.isEmpty ? null : _storageBucket,
      iosBundleId: _iosBundleId.isEmpty ? null : _iosBundleId,
      authDomain: _authDomain.isEmpty ? null : _authDomain,
    );
  }
}
