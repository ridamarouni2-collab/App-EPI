import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'core/backend/backend.dart';
import 'core/config/firebase_config.dart';
import 'core/widgets/configuration_error_app.dart';
import 'core/services/preferences_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final backend = await Backend.initialize();
  if (FirebaseConfig.requireFirebase && !backend.isFirebase) {
    runApp(const ConfigurationErrorApp());
    return;
  }
  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        backendProvider.overrideWithValue(backend),
      ],
      child: const UndergroundScanApp(),
    ),
  );
}
