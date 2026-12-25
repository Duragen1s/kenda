import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kenda_mobile/config/routes.dart';
import 'package:kenda_mobile/main.dart';
import 'package:kenda_mobile/services/voice_engine.dart';
import 'package:kenda_mobile/widgets/kenda_logo.dart';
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

  testWidgets('01 Onboarding welcome renders logo and let\'s go button',
      (tester) async {
    setMobileViewport(tester);
    await tester.pumpWidget(buildApp(initialRoute: AppRoutes.welcome));
    await tester.pump();

    expect(find.byType(KendaLogo), findsOneWidget);
    expect(find.text('kenda'), findsOneWidget);
    expect(find.text("let's go!"), findsOneWidget);
    expect(find.text('terms & privacy ↗'), findsOneWidget);
  });

  testWidgets('03 Walkie-Talkie Home renders active friend and PTT controls',
      (tester) async {
    setMobileViewport(tester);
    await tester.pumpWidget(buildApp(initialRoute: AppRoutes.home));
    await tester.pump();

    expect(find.text('Devi'), findsOneWidget);
    expect(find.text('hold to talk'), findsOneWidget);
    expect(find.text('1'), findsOneWidget); // pending request badge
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

  testWidgets('All 19 routes render cleanly without overflow at 390x844',
      (tester) async {
    setMobileViewport(tester);
    final allRoutes = KendaApp.routes.keys.toList();
    expect(allRoutes.length, 19);

    for (final route in allRoutes) {
      await tester.pumpWidget(buildApp(initialRoute: route));
      await tester.pump(const Duration(milliseconds: 50));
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
