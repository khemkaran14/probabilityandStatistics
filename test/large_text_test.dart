import 'package:chance/lessons/registry.dart';
import 'package:chance/screens/lesson_screen.dart';
import 'package:chance/screens/onboarding_screen.dart';
import 'package:chance/screens/paywall_screen.dart';
import 'package:chance/screens/profile_screen.dart';
import 'package:chance/screens/quiz_screen.dart';
import 'package:chance/screens/shell_screen.dart';
import 'package:chance/screens/sign_in_screen.dart';
import 'package:chance/services/account_service.dart';
import 'package:chance/state/app_state.dart';
import 'package:chance/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// Many Android users set large system text. Every screen must still fit a
/// small 360 dp phone with an on-screen gesture bar, without anything cut off.
const _scales = [1.3, 2.0];

Widget _app(AppState state, Widget home, double scale) => AppScope(
      state: state,
      child: MaterialApp(
        theme: buildAppTheme(),
        builder: (context, child) {
          const bars = EdgeInsets.only(top: 24, bottom: 48);
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(scale),
              padding: bars,
              viewPadding: bars,
            ),
            child: child!,
          );
        },
        home: home,
      ),
    );

/// Runs [body] on a small phone and collects every layout error.
Future<List<String>> _layoutErrors(WidgetTester tester, Future<void> Function() body) async {
  tester.view.physicalSize = const Size(1080, 2220);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final errors = <String>[];
  final previous = FlutterError.onError;
  FlutterError.onError = (details) => errors.add(details.exceptionAsString().split('\n').first);
  try {
    await body();
  } finally {
    FlutterError.onError = previous;
  }
  return errors;
}

void main() {
  for (final scale in _scales) {
    group('text ×$scale', () {
      for (final spec in lessonRegistry.values) {
        testWidgets('${spec.id}: lesson and quiz fit', (tester) async {
          final errors = await _layoutErrors(tester, () async {
            await tester.pumpWidget(_app(makeState(), LessonScreen(spec: spec), scale));
            await tester.pump(const Duration(seconds: 1));
            final quiz = find.textContaining('Quick check');
            for (var tries = 0; tries < 3 && (tries == 0 || quiz.evaluate().isEmpty); tries++) {
              await tester.scrollUntilVisible(quiz, 300, scrollable: find.byType(Scrollable).first);
              await tester.pump(const Duration(milliseconds: 100));
            }
            final state = makeState();
            await tester.pumpWidget(_app(state, QuizScreen.forLesson(spec, state), scale));
            await tester.pump(const Duration(milliseconds: 300));
          });
          expect(errors, isEmpty);
        });
      }

      final screens = <String, Widget Function()>{
        'welcome pages': () => const OnboardingScreen(),
        'sign-in': () => const SignInScreen(),
        'profile setup': () => const ProfileSetupScreen(),
        'profile': () => const ProfileScreen(),
        'paywall': () => const PaywallScreen(),
        'tabs': () => const ShellScreen(),
      };
      for (final MapEntry(key: name, value: build) in screens.entries) {
        testWidgets('$name fit', (tester) async {
          final errors = await _layoutErrors(tester, () async {
            final accounts = FakeAccountService(verifiesPhone: false)
              ..user = const AccountUser(uid: 'u', name: 'Asha Kumari Sharma', email: 'asha.kumari.sharma@example.com');
            await tester.pumpWidget(_app(makeState(accounts: accounts), build(), scale));
            await tester.pump(const Duration(milliseconds: 500));
            if (name == 'tabs') {
              for (final tab in ['Practice', 'Progress', 'Settings']) {
                await tester.tap(find.text(tab).last);
                await tester.pump(const Duration(milliseconds: 500));
              }
            }
          });
          expect(errors, isEmpty);
        });
      }
    });
  }
}
