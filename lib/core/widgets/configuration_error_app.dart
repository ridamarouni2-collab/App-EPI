import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import 'app_logo.dart';

/// Shown by store builds (REQUIRE_FIREBASE=true) when no Firebase
/// configuration was supplied: a production app must never silently run
/// in demo mode. Bilingual on purpose (localization is not loaded yet).
class ConfigurationErrorApp extends StatelessWidget {
  const ConfigurationErrorApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light(),
    home: const Scaffold(
      backgroundColor: AppColors.navy,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppLogo(size: 88),
                SizedBox(height: 24),
                Text(
                  'Configuration manquante',
                  key: Key('config.error'),
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  "Cette version doit être connectée au serveur de l'entreprise (Firebase), mais aucune configuration n'a été fournie lors de la compilation. Contactez votre administrateur.",
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70),
                ),
                SizedBox(height: 24),
                Directionality(
                  textDirection: TextDirection.rtl,
                  child: Column(
                    children: [
                      Text(
                        'إعدادات مفقودة',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'يجب ربط هذا الإصدار بخادم الشركة (Firebase)، لكن لم يتم توفير أي إعدادات عند الإنشاء. تواصل مع المسؤول.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white70),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
