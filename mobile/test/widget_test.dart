import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kenda_mobile/config/routes.dart';
import 'package:kenda_mobile/main.dart';
import 'package:kenda_mobile/services/voice_engine.dart';
import 'package:kenda_mobile/widgets/kenda_logo.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  void setMobileViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Widget buildApp({String initialRoute = AppRoutes.welcome}) {
    return KendaApp(
      initialRoute: initialRoute,
      voiceEngine: DemoVoiceEngine(),
    );
  }

  testWidgets('01 Onboarding welcome matches Stitch (logo only) and gates terms',
      (tester) async {
    setMobileViewport(tester);
    await tester.pumpWidget(buildApp(initialRoute: AppRoutes.welcome));
    await tester.pump();

    expect(find.byType(KendaLogo), findsOneWidget);
    // Stitch Screen 01 has NO wordmark text below the logo
    expect(find.text('kenda'), findsNothing);
    expect(find.text("let's go!"), findsOneWidget);
    expect(find.text('terms & privacy ↗'), findsOneWidget);

    // Disabled until checkbox is ticked
    await tester.tap(find.byKey(const Key('onboarding_lets_go_btn')));
    await tester.pumpAndSettle();
    expect(find.text("let's go!"), findsOneWidget);

    // Tick checkbox -> button enables and navigates to Sign-In
    await tester.tap(find.byKey(const Key('onboarding_terms_checkbox')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding_lets_go_btn')));
    await tester.pumpAndSettle();
    expect(find.text('Sign in with Google'), findsOneWidget);
  });

  testWidgets('03 Walkie-Talkie Home renders active friend and PTT controls',
      (tester) async {
    setMobileViewport(tester);
    await tester.pumpWidget(buildApp(initialRoute: AppRoutes.home));
    await tester.pump();

    expect(find.text('Devi'), findsOneWidget);
    expect(find.text('hold to talk'), findsOneWidget);
    expect(find.byIcon(Icons.person_add_alt_1_rounded), findsOneWidget);
    // Mobile (<600px) must stay pure Stitch with NO NavigationRail or bottom nav bar
    expect(find.byType(NavigationRail), findsNothing);
    expect(find.byType(BottomNavigationBar), findsNothing);
  });

  testWidgets('13 Enter Age blocks <13 with inline error', (tester) async {
    setMobileViewport(tester);
    await tester.pumpWidget(buildApp(initialRoute: AppRoutes.enterAge));
    await tester.pump();

    await tester.enterText(find.byType(TextField), '10');
    await tester.tap(find.text('continue'));
    await tester.pump();

    expect(
      find.text('sorry, you must be 13 or older to continue'),
      findsOneWidget,
    );
  });

  testWidgets('Choose Username validates >=3 chars and checks availability',
      (tester) async {
    setMobileViewport(tester);
    await tester.pumpWidget(buildApp(initialRoute: AppRoutes.chooseUsername));
    await tester.pump();

    expect(find.text('pick a username'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('username_input')), 'ab');
    await tester.tap(find.byKey(const Key('username_continue_btn')));
    await tester.pump();
    expect(
      find.text('use at least 3 letters, numbers, or underscores'),
      findsOneWidget,
    );

    await tester.enterText(find.byKey(const Key('username_input')), 'Ponkra_1');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();
    expect(find.text('available'), findsOneWidget);
  });

  testWidgets('10 Live Audio toggles Ghost Mode overlay and resumes',
      (tester) async {
    setMobileViewport(tester);
    await tester.pumpWidget(buildApp(initialRoute: AppRoutes.liveCall));
    await tester.pump();

    expect(find.text('live audio'), findsOneWidget);
    await tester.tap(find.text('pull down to ghost'));
    await tester.pump();

    expect(find.byKey(const Key('ghost_mode_overlay')), findsOneWidget);
    expect(find.text('ghost mode'), findsOneWidget);
    expect(find.text('resume'), findsOneWidget);

    await tester.tap(find.byKey(const Key('ghost_resume_btn')));
    await tester.pump();
    expect(find.byKey(const Key('ghost_mode_overlay')), findsNothing);
    expect(find.text('live audio'), findsOneWidget);
  });

  testWidgets('04 Friends Drawer opens REAL QrImageView sheet', (tester) async {
    setMobileViewport(tester);
    await tester.pumpWidget(buildApp(initialRoute: AppRoutes.friendsDrawer));
    await tester.pump();

    expect(find.byKey(const Key('drawer_requests_banner')), findsOneWidget);
    await tester.tap(find.byKey(const Key('drawer_qr_btn')));
    await tester.pumpAndSettle();

    expect(find.text('my qr code'), findsOneWidget);
    expect(find.byType(QrImageView), findsOneWidget);
    expect(find.text('let a friend scan to add you'), findsOneWidget);
  });

  testWidgets('All 22 routes render cleanly without overflow at 390x844',
      (tester) async {
    setMobileViewport(tester);
    final allRoutes = KendaApp.routes.keys.toList();
    expect(allRoutes.length, 22);

    for (final route in allRoutes) {
      await tester.pumpWidget(buildApp(initialRoute: route));
      await tester.pump(const Duration(milliseconds: 60));
      final err = tester.takeException();
      expect(err, isNull, reason: 'Route $route threw an exception: $err');
    }
  });

  testWidgets('08 Email/Phone Auth enforces 10–15 digit phone validation',
      (tester) async {
    setMobileViewport(tester);
    await tester.pumpWidget(buildApp(initialRoute: AppRoutes.emailPhoneAuth));
    await tester.pump();

    await tester.tap(find.text('phone'));
    await tester.pump();

    await tester.enterText(find.byType(TextField), '123456789'); // 9 digits
    await tester.tap(find.text('send code'));
    await tester.pump();

    expect(
      find.text('enter a valid phone number (10–15 digits)'),
      findsOneWidget,
    );
  });
}
