import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:underground_scan_ai/app/routes.dart';
import 'package:underground_scan_ai/core/backend/backend.dart';
import 'package:underground_scan_ai/features/authentication/presentation/login_screen.dart';
import 'package:underground_scan_ai/features/dashboard/presentation/dashboard_screen.dart';
import 'package:underground_scan_ai/features/settings/presentation/user_management_screen.dart';

import '../helpers.dart';

List<Override> firebaseBackend({Map<String, dynamic>? claims, FakeFirebaseFirestore? db}) => [
      backendProvider.overrideWithValue(const Backend.firebase(projectId: 'demo-test')),
      firebaseAuthProvider.overrideWithValue(MockFirebaseAuth(
        mockUser: MockUser(uid: 'f-1', email: 'leila@acme.com', displayName: 'Leila', customClaim: claims ?? {}),
      )),
      firestoreProvider.overrideWithValue(db ?? FakeFirebaseFirestore()),
    ];

Future<void> openSettings(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('dashboard.settings')));
  await tester.pumpAndSettle();
}

void main() {
  group('demo backend', () {
    testWidgets('settings states that data stays local', (tester) async {
      await pumpApp(tester, prefs: {'auth.demoSessionEmail': 'inspecteur@demo.local'});
      await openSettings(tester);
      expect(find.text('Mode démonstration local (aucune donnée envoyée)'), findsOneWidget);
      expect(find.byKey(const Key('settings.demoData')), findsOneWidget);
    });

    testWidgets('only administrators see user management', (tester) async {
      await pumpApp(tester, prefs: {'auth.demoSessionEmail': 'hse@demo.local'});
      await openSettings(tester);
      expect(find.byKey(const Key('settings.manageUsers')), findsNothing);

      // Direct navigation is blocked as well.
      final container = ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
      container.read(routerProvider).go(AppRoutes.users);
      await tester.pumpAndSettle();
      expect(find.byType(UserManagementScreen), findsNothing);
      expect(find.byType(DashboardScreen), findsOneWidget);
    });

    testWidgets('admin sees demo accounts read-only, controls disabled', (tester) async {
      await pumpApp(tester, prefs: {'auth.demoSessionEmail': 'admin@demo.local'});
      await openSettings(tester);
      await tester.tap(find.byKey(const Key('settings.manageUsers')));
      await tester.pumpAndSettle();

      expect(find.byType(UserManagementScreen), findsOneWidget);
      expect(find.byType(BackButton), findsOneWidget);
      expect(find.textContaining('lecture seule'), findsOneWidget);
      expect(find.text('maintenance@demo.local'), findsOneWidget);
      final switches = tester.widgetList<SwitchListTile>(find.byType(SwitchListTile));
      expect(switches.length, 4);
      expect(switches.every((s) => s.onChanged == null), isTrue);
    });
  });

  group('Firebase backend', () {
    testWidgets('login screen has no demo panel; role claim grants access', (tester) async {
      final db = FakeFirebaseFirestore();
      await db.collection('scan_sessions').add({'site_id': 's1'});
      await db.collection('risk_zones').add({'status': 'open'});
      await db.collection('users').doc('f-1').set({'display_name': 'Leila Benali'});
      await pumpApp(tester, backendOverrides: firebaseBackend(claims: {'role': 'hse'}, db: db));

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.text('Mode démonstration local'), findsNothing);

      await signIn(tester, email: 'leila@acme.com', password: 'Secret123');
      expect(find.byType(DashboardScreen), findsOneWidget);
      expect(find.text('Bonjour, Leila Benali'), findsOneWidget);
      expect(find.text('DÉMO'), findsNothing);
      // Real counts from Firestore: 0 inspections, 1 session, 0, 0, 1 open zone.
      expect(find.text('1'), findsNWidgets(2));

      await openSettings(tester);
      expect(find.text('Firebase — projet demo-test'), findsOneWidget);
      expect(find.byKey(const Key('settings.demoData')), findsNothing,
          reason: 'demo data is never offered with a real backend');
    });

    testWidgets('an account without role is told it is pending activation', (tester) async {
      await pumpApp(tester, backendOverrides: firebaseBackend());
      await signIn(tester, email: 'leila@acme.com', password: 'Secret123');
      expect(find.byType(DashboardScreen), findsNothing);
      expect(find.textContaining("en attente d'activation"), findsOneWidget);
    });

    testWidgets('administrator lists users from Firestore with editable controls', (tester) async {
      final db = FakeFirebaseFirestore();
      await db.collection('users').doc('f-1').set({'email': 'leila@acme.com', 'display_name': 'Leila', 'role': 'administrator'});
      await db.collection('users').doc('u-2').set({'email': 'new@acme.com', 'display_name': 'Nouveau', 'role': null, 'active': true});
      await pumpApp(tester, backendOverrides: firebaseBackend(claims: {'role': 'administrator'}, db: db));
      await signIn(tester, email: 'leila@acme.com', password: 'Secret123');
      await openSettings(tester);
      await tester.tap(find.byKey(const Key('settings.manageUsers')));
      await tester.pumpAndSettle();

      expect(find.textContaining('lecture seule'), findsNothing);
      expect(find.text('Leila (vous)'), findsOneWidget);
      expect(find.text('Aucun rôle (en attente)'), findsOneWidget);
      final mine = tester.widget<SwitchListTile>(find.byKey(const Key('users.active.f-1')));
      final other = tester.widget<SwitchListTile>(find.byKey(const Key('users.active.u-2')));
      expect(mine.onChanged, isNull, reason: 'no self-lockout');
      expect(other.onChanged, isNotNull);
    });
  });

  testWidgets('deep link to user management keeps a back stack', (tester) async {
    tester.binding.platformDispatcher.defaultRouteNameTestValue = '/dashboard/settings/users';
    addTearDown(tester.binding.platformDispatcher.clearDefaultRouteNameTestValue);
    await pumpApp(tester, prefs: {'auth.demoSessionEmail': 'admin@demo.local'});
    expect(find.byType(UserManagementScreen), findsOneWidget);
    await goBack(tester);
    expect(find.text('Paramètres'), findsOneWidget);
    await goBack(tester);
    expect(find.byType(DashboardScreen), findsOneWidget);
  });
}
