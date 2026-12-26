import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kenda_mobile/config/routes.dart';
import 'package:kenda_mobile/main.dart';
import 'package:kenda_mobile/services/storage_service.dart';
import 'package:kenda_mobile/services/voice_engine.dart';
import 'package:kenda_mobile/state/settings_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  void setViewport(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Future<Widget> buildApp({
    required String initialRoute,
    String themeMode = 'dark',
    String accent = 'red',
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final settings = SettingsProvider(storage: StorageService(prefs));
    await settings.setThemeModePref(themeMode);
    await settings.setAccentPreset(accent);
    return KendaApp(
      settings: settings,
      initialRoute: initialRoute,
      voiceEngine: DemoVoiceEngine(),
    );
  }

  testWidgets('Tablet (768x1024) shows NavigationRail on main shell routes',
      (tester) async {
    setViewport(tester, const Size(768, 1024));
    final app = await buildApp(initialRoute: AppRoutes.home);
    await tester.pumpWidget(app);
    await tester.pump();

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.text('talk'), findsOneWidget);
    expect(find.text('people'), findsOneWidget);
    expect(find.text('activity'), findsWidgets);
    expect(find.text('settings'), findsOneWidget);
  });

  testWidgets('Desktop (1440x900) shows Sidebar with quick switch & shortcuts',
      (tester) async {
    setViewport(tester, const Size(1440, 900));
    final app = await buildApp(initialRoute: AppRoutes.friendsDrawer);
    await tester.pumpWidget(app);
    await tester.pump();

    expect(find.text('quick switch'), findsOneWidget);
    expect(find.text('Space'), findsOneWidget);
    expect(find.text('talk / stop'), findsOneWidget);
  });

  testWidgets('Light theme renders main routes cleanly without overflow',
      (tester) async {
    setViewport(tester, const Size(390, 844));
    final mainRoutes = [
      AppRoutes.home,
      AppRoutes.friendsDrawer,
      AppRoutes.activity,
      AppRoutes.settings,
      AppRoutes.safetyPrivacy,
      AppRoutes.incomingRequest,
      AppRoutes.editProfile,
      AppRoutes.powerMoves,
      AppRoutes.dangerZone,
      AppRoutes.addFriendPin,
    ];
    for (final route in mainRoutes) {
      final app = await buildApp(initialRoute: route, themeMode: 'light');
      await tester.pumpWidget(app);
      await tester.pump(const Duration(milliseconds: 60));
      final err = tester.takeException();
      expect(err, isNull, reason: 'Light theme route $route threw: $err');
    }
  });

  testWidgets('Requests Hub switches between incoming & outgoing tabs',
      (tester) async {
    setViewport(tester, const Size(390, 844));
    final app = await buildApp(initialRoute: AppRoutes.incomingRequest);
    await tester.pumpWidget(app);
    await tester.pump();

    expect(find.text('Ponkra'), findsOneWidget);
    await tester.tap(find.byKey(const Key('requests_tab_outgoing')));
    await tester.pump();
    expect(find.text('no sent requests'), findsOneWidget);
  });

  testWidgets('Activity Hub filters events by all / missed / calls',
      (tester) async {
    setViewport(tester, const Size(390, 844));
    final app = await buildApp(initialRoute: AppRoutes.activity);
    await tester.pumpWidget(app);
    await tester.pump();

    expect(find.text('metadata only — zero audio is ever recorded'),
        findsOneWidget);
    await tester.tap(find.byKey(const Key('activity_filter_missed')));
    await tester.pump();
    expect(find.textContaining('missed live call'), findsOneWidget);
  });

  testWidgets('Safety & Privacy displays PIN rotation, sessions, and export',
      (tester) async {
    setViewport(tester, const Size(390, 844));
    final app = await buildApp(initialRoute: AppRoutes.safetyPrivacy);
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('discoverable_toggle')), findsOneWidget);
    expect(find.byKey(const Key('rotate_pin_btn')), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const Key('export_data_btn')),
      200,
    );
    expect(find.byKey(const Key('export_data_btn')), findsOneWidget);
  });

  testWidgets('Friends Drawer smart search filters friends list',
      (tester) async {
    setViewport(tester, const Size(390, 844));
    final app = await buildApp(initialRoute: AppRoutes.friendsDrawer);
    await tester.pumpWidget(app);
    await tester.pump();

    await tester.tap(find.byIcon(Icons.search_rounded));
    await tester.pump();
    await tester.enterText(
      find.byKey(const Key('friends_search_input')),
      'devi',
    );
    await tester.pump();
    expect(find.text('Devi'), findsOneWidget);
    expect(find.text('Dev'), findsNothing);
  });

  testWidgets('Choose Username shows suggestions when username is taken',
      (tester) async {
    setViewport(tester, const Size(390, 844));
    final app = await buildApp(initialRoute: AppRoutes.chooseUsername);
    await tester.pumpWidget(app);
    await tester.pump();

    await tester.enterText(find.byKey(const Key('username_input')), 'admin');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();
    expect(find.text('already taken'), findsOneWidget);
    expect(find.text('@admin_1'), findsOneWidget);
  });
}
