import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/firebase_config.dart';

enum BackendKind {
  /// Local, offline, clearly-labelled demo mode (no Firebase configured).
  demo,

  /// Firebase Authentication, Cloud Firestore, Storage and Functions.
  firebase,
}

class Backend {
  const Backend.demo()
      : kind = BackendKind.demo,
        projectId = null,
        usesEmulator = false;

  const Backend.firebase({required this.projectId, this.usesEmulator = false})
      : kind = BackendKind.firebase;

  final BackendKind kind;
  final String? projectId;
  final bool usesEmulator;

  bool get isFirebase => kind == BackendKind.firebase;

  /// Initializes Firebase when build-time configuration is present.
  static Future<Backend> initialize() async {
    final options = FirebaseConfig.currentPlatform;
    if (options == null) return const Backend.demo();
    await Firebase.initializeApp(options: options);
    const host = FirebaseConfig.emulatorHost;
    if (host.isNotEmpty) {
      await FirebaseAuth.instance.useAuthEmulator(host, 9099);
      FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
      await FirebaseStorage.instance.useStorageEmulator(host, 9199);
      FirebaseFunctions.instanceFor(region: FirebaseConfig.functionsRegion)
          .useFunctionsEmulator(host, 5001);
    }
    return Backend.firebase(projectId: options.projectId, usesEmulator: host.isNotEmpty);
  }
}

/// Overridden in `main()` with the result of [Backend.initialize].
final backendProvider = Provider<Backend>((ref) => const Backend.demo());

// Firebase SDK instances; overridden with fakes in tests.
final firebaseAuthProvider = Provider<FirebaseAuth>((ref) => FirebaseAuth.instance);
final firestoreProvider = Provider<FirebaseFirestore>((ref) => FirebaseFirestore.instance);
final firebaseStorageProvider = Provider<FirebaseStorage>((ref) => FirebaseStorage.instance);
final firebaseFunctionsProvider = Provider<FirebaseFunctions>(
  (ref) => FirebaseFunctions.instanceFor(region: FirebaseConfig.functionsRegion),
);
