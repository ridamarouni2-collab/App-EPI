import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:underground_scan_ai/app/routes.dart';
import 'package:underground_scan_ai/features/ar_visualization/presentation/ar_view_screen.dart';

import '../helpers.dart';
import 'phase3_test.dart' show overrides, containerOf;

void main() {
  testWidgets('AR module: disclaimer, and an honest notice where AR is not available', (tester) async {
    await pumpApp(tester, prefs: {'auth.demoSessionEmail': 'inspecteur@demo.local'}, extraOverrides: overrides);
    await tester.tap(find.byKey(const Key('module.ar')));
    await tester.pumpAndSettle();
    expect(find.byType(ArViewScreen), findsOneWidget);
    expect(find.textContaining('Elle ne détecte rien sous le béton'), findsOneWidget);
    expect(find.byKey(const Key('ar.unsupported')), findsOneWidget);
    expect(find.textContaining('Sur Android'), findsOneWidget);
    expect(find.text('Estimé (suspecté)'), findsOneWidget);
    await tester.tap(find.text('Ouvrir la carte réseau'));
    await tester.pumpAndSettle();
    expect(find.text('Carte réseau'), findsOneWidget);
  });

  testWidgets('device without ARKit gets the device notice', (tester) async {
    await pumpApp(tester,
        prefs: {'auth.demoSessionEmail': 'hse@demo.local'},
        extraOverrides: [...overrides, arAvailabilityProvider.overrideWith((ref) async => ArAvailability.unsupportedDevice)]);
    containerOf(tester).read(routerProvider).go(AppRoutes.ar);
    await tester.pumpAndSettle();
    expect(find.text('Cet appareil ne prend pas en charge le suivi ARKit.'), findsOneWidget);
  });
}
