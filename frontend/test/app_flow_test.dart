import 'package:binbuddy/app.dart';
import 'package:binbuddy/models/backend_health.dart';
import 'package:binbuddy/providers/locale_provider.dart';
import 'package:binbuddy/services/auth/auth_api.dart';
import 'package:binbuddy/services/auth/token_storage.dart';
import 'package:binbuddy/services/chat_api.dart';
import 'package:binbuddy/services/collector_api.dart';
import 'package:binbuddy/services/health_service.dart';
import 'package:binbuddy/services/learn_api.dart';
import 'package:binbuddy/services/scan_api.dart';
import 'package:binbuddy/services/speech/speech_input.dart';
import 'package:binbuddy/services/speech/speech_output.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fakes.dart';

class Fakes {
  final scan = FakeScanApi();
  final collector = FakeCollectorApi();
  final learn = FakeLearnApi();
  final auth = FakeAuthApi();
  final tokens = MemoryTokenStorage();
}

/// Full app with every network/device service replaced by a fake.
Future<Fakes> pumpFullApp(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({'onboarding_complete': true});
  final sp = await SharedPreferences.getInstance();
  final f = Fakes();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(sp),
      backendHealthProvider.overrideWith((ref) async => const BackendHealth(
          status: 'ok', database: 'ok', version: '0.1.0', environment: 'test')),
      tokenStorageProvider.overrideWithValue(f.tokens),
      authApiProvider.overrideWithValue(f.auth),
      chatApiProvider.overrideWithValue(FakeChatApi()),
      scanApiProvider.overrideWithValue(f.scan),
      imagePickerProvider.overrideWithValue(FakeImagePicker()),
      collectorApiProvider.overrideWithValue(f.collector),
      learnApiProvider.overrideWithValue(f.learn),
      speechInputProvider.overrideWithValue(FakeSpeechInput()),
      speechOutputProvider.overrideWithValue(FakeSpeechOutput()),
    ],
    child: const BinBuddyApp(),
  ));
  await tester.pump(const Duration(milliseconds: 1300)); // splash
  await tester.pumpAndSettle();
  return f;
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).first);
  await tester.pumpAndSettle();
  await tester.tap(find.text(text).first);
  await tester.pumpAndSettle();
}

Finder listScrollable() =>
    find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first;

void main() {
  testWidgets('scan: photo → clarifying question → result → report', (tester) async {
    final f = await pumpFullApp(tester);
    await tapText(tester, 'Scan Waste');
    await tapText(tester, 'Take a photo');
    expect(find.byType(Image), findsOneWidget);

    await tapText(tester, 'Find out where it goes');
    expect(find.text('What is it mainly made of?'), findsOneWidget);
    expect(find.textContaining('Sample mode'), findsOneWidget);

    await tapText(tester, 'Glass');
    expect(f.scan.hints.last, 'Glass');
    expect(find.text('Glass bottle or jar'), findsOneWidget);
    expect(find.text('Goes in: Dry'), findsOneWidget);
    expect(find.text('Usually recyclable.'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Report a wrong result'), 200, scrollable: listScrollable());
    await tester.tap(find.text('Report a wrong result'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wet').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send report'));
    await tester.pumpAndSettle();
    expect(f.scan.reports, ['wet']);
    expect(find.textContaining('Thank you!'), findsOneWidget);
  });

  testWidgets('collector: material → quantity → transparent breakdown', (tester) async {
    final f = await pumpFullApp(tester);
    await tapText(tester, 'Collector Support');
    expect(find.text('Plastic bottles (PET)'), findsOneWidget);
    expect(find.text('₹10.00 – ₹18.00 per kg'), findsOneWidget);
    expect(find.textContaining('Sample prices'), findsOneWidget);

    await tapText(tester, 'Plastic bottles (PET)');
    await tester.enterText(find.byType(TextField), '5');
    await tapText(tester, 'Calculate');
    expect(f.collector.requests, ['PET_BOTTLE|5|average']);

    await tester.scrollUntilVisible(find.text('₹50.00 – ₹90.00'), 200, scrollable: listScrollable());
    expect(find.text('₹50.00 – ₹90.00'), findsOneWidget);
    expect(find.text('+10 points (2.00 per kg)'), findsOneWidget);
    expect(find.text('Sample price'), findsOneWidget);
  });

  testWidgets('learn: lesson → quiz with feedback → retry → completed', (tester) async {
    final f = await pumpFullApp(tester);
    await tester.tap(find.text('Learn'));
    await tester.pumpAndSettle();
    expect(find.text('0 of 2 lessons completed'), findsOneWidget);

    await tapText(tester, 'The 4 types of household waste');
    expect(find.text('In India, homes separate waste into four types.'), findsOneWidget);
    await tapText(tester, 'Take the quiz');

    // First try: one wrong answer
    await tapText(tester, 'Dry waste');
    expect(find.text('Not quite.'), findsOneWidget);
    await tapText(tester, 'Next');
    await tapText(tester, 'Special care waste');
    expect(find.text('Correct!'), findsOneWidget);
    await tapText(tester, 'See my score');
    expect(find.text('1 / 2'), findsOneWidget);

    // Retry and pass
    await tapText(tester, 'Try again');
    await tapText(tester, 'Wet waste');
    await tapText(tester, 'Next');
    await tapText(tester, 'Special care waste');
    await tapText(tester, 'See my score');
    expect(find.text('2 / 2'), findsOneWidget);
    expect(f.learn.submitted, {1: 12, 2: 21});
    expect(find.textContaining('Log in to save'), findsOneWidget);

    await tapText(tester, 'Back'); // quiz → lesson
    await tester.pageBack(); // lesson → list
    await tester.pumpAndSettle();
    expect(find.text('1 of 2 lessons completed'), findsOneWidget);
  });

  testWidgets('login is optional; wrong password shows error; success shows points', (tester) async {
    final f = await pumpFullApp(tester);
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('You are using BinBuddy as a guest'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Log in'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'asha@example.com');
    await tester.enterText(find.byType(TextFormField).at(1), 'wrong-pass1');
    await tester.tap(find.widgetWithText(FilledButton, 'Log in'));
    await tester.pumpAndSettle();
    expect(find.text('Incorrect email or password.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(1), 'recycle123');
    await tester.tap(find.widgetWithText(FilledButton, 'Log in'));
    await tester.pumpAndSettle();
    expect(f.tokens.tokens?.accessToken, 'access');
    expect(find.text('Asha'), findsOneWidget);
    expect(find.text('20 points'), findsOneWidget);

    await tester.ensureVisible(find.text('Log out'));
    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    expect(f.tokens.tokens, isNull);
    expect(find.text('You are using BinBuddy as a guest'), findsOneWidget);
  });
}
