import 'package:binbuddy/app.dart';
import 'package:binbuddy/models/backend_health.dart';
import 'package:binbuddy/providers/locale_provider.dart';
import 'package:binbuddy/services/auth/token_storage.dart';
import 'package:binbuddy/services/health_service.dart';
import 'package:binbuddy/services/scan_api.dart';
import 'package:binbuddy/services/speech/speech_output.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fakes.dart';

Future<void> pumpApp(WidgetTester tester, {Map<String, Object> prefs = const {}}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final sp = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sp),
        // No real network in tests: pretend the backend is healthy.
        backendHealthProvider.overrideWith((ref) async => const BackendHealth(
              status: 'ok', database: 'ok', version: '0.1.0', environment: 'test')),
        tokenStorageProvider.overrideWithValue(MemoryTokenStorage()),
        speechOutputProvider.overrideWithValue(FakeSpeechOutput()),
        imagePickerProvider.overrideWithValue(FakeImagePicker()),
      ],
      child: const BinBuddyApp(),
    ),
  );
}

/// Waits past the splash screen.
Future<void> passSplash(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 1300));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('first launch: splash → language → intro → home, in Hindi', (tester) async {
    await pumpApp(tester);
    expect(find.text('Your friend for clean, sorted waste'), findsOneWidget);

    await passSplash(tester);
    expect(find.text('Choose your language'), findsOneWidget);

    await tester.tap(find.text('हिन्दी'));
    await tester.pumpAndSettle();
    expect(find.text('अपनी भाषा चुनें'), findsOneWidget); // screen switched to Hindi

    await tester.tap(find.text('आगे बढ़ें'));
    await tester.pumpAndSettle();
    expect(find.text('अपना कचरा स्कैन करें'), findsOneWidget);

    await tester.tap(find.text('छोड़ें'));
    await tester.pumpAndSettle();
    expect(find.text('नमस्ते! आप क्या करना चाहेंगे?'), findsOneWidget);
  });

  testWidgets('intro "Next" goes through all three pages', (tester) async {
    await pumpApp(tester);
    await passSplash(tester);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Ask or talk'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    expect(find.text('Hello! What would you like to do?'), findsOneWidget);
  });

  testWidgets('returning user goes straight to home with all 5 features', (tester) async {
    await pumpApp(tester, prefs: {'onboarding_complete': true});
    await passSplash(tester);
    for (final title in [
      'Ask BinBuddy',
      'Scan Waste',
      'Talk to BinBuddy',
      'Collector Support',
      'Learn & Recycle',
    ]) {
      expect(find.text(title), findsOneWidget, reason: title);
    }
    expect(find.text('Separate waste into 4 types'), findsOneWidget);
  });

  testWidgets('Scan Waste opens the scanner (Phase 4 replaced the "coming soon" page)',
      (tester) async {
    await pumpApp(tester, prefs: {'onboarding_complete': true});
    await passSplash(tester);

    await tester.tap(find.text('Scan Waste'));
    await tester.pumpAndSettle();
    expect(find.text('Take a photo'), findsOneWidget);
    expect(find.text('Choose from gallery'), findsOneWidget);
  });

  testWidgets('settings: change language and open system check', (tester) async {
    await pumpApp(tester, prefs: {'onboarding_complete': true});
    await passSplash(tester);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Text size'), 200);
    expect(find.text('Text size'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('हिन्दी'), -200);
    await tester.tap(find.text('हिन्दी'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('अक्षरों का आकार'), 200);
    expect(find.text('अक्षरों का आकार'), findsOneWidget);

    final link = find.text('सिस्टम जाँच (डेवलपर्स के लिए)');
    await tester.scrollUntilVisible(link, 200);
    await tester.tap(link);
    await tester.pumpAndSettle();
    expect(find.text('जुड़ा हुआ है'), findsWidgets); // server + database connected
  });

  testWidgets('saved Hindi preference is restored', (tester) async {
    await pumpApp(tester, prefs: {'language_code': 'hi', 'onboarding_complete': true});
    await passSplash(tester);
    expect(find.text('नमस्ते! आप क्या करना चाहेंगे?'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
  });
}
