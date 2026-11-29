import 'package:binbuddy/features/voice/presentation/voice_screen.dart';
import 'package:binbuddy/l10n/generated/app_localizations.dart';
import 'package:binbuddy/providers/locale_provider.dart';
import 'package:binbuddy/services/chat_api.dart';
import 'package:binbuddy/services/speech/speech_input.dart';
import 'package:binbuddy/services/speech/speech_output.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fakes.dart';

class _Fakes {
  _Fakes(this.api, this.input, this.output);

  final FakeChatApi api;
  final FakeSpeechInput input;
  final FakeSpeechOutput output;
}

Future<_Fakes> pumpVoice(
  WidgetTester tester, {
  FakeSpeechInput? input,
  FakeSpeechOutput? output,
  String language = 'en',
}) async {
  SharedPreferences.setMockInitialValues({'language_code': language});
  final sp = await SharedPreferences.getInstance();
  final fakes = _Fakes(FakeChatApi(), input ?? FakeSpeechInput(), output ?? FakeSpeechOutput());
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sp),
        chatApiProvider.overrideWithValue(fakes.api),
        speechInputProvider.overrideWithValue(fakes.input),
        speechOutputProvider.overrideWithValue(fakes.output),
      ],
      child: MaterialApp(
        locale: Locale(language),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const VoiceScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return fakes;
}

Future<void> tapMic(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.mic));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('speak → question sent → answer shown and read aloud', (tester) async {
    final f = await pumpVoice(tester);
    expect(find.text('Tap the microphone and ask your question'), findsOneWidget);

    await tapMic(tester);

    expect(f.input.usedLocales, ['en_IN']);
    expect(f.api.sent, ['where do old batteries go']);
    expect(find.text('where do old batteries go'), findsOneWidget); // text alternative
    expect(find.text('Tape the terminals and keep them apart.'), findsOneWidget);
    expect(f.output.spoken, ['Tape the terminals and keep them apart.']);
    expect(f.output.languages, ['en']);
    expect(find.text('Replay answer'), findsOneWidget);
    expect(find.textContaining('Sample mode'), findsOneWidget);
  });

  testWidgets('replay reads the last answer again', (tester) async {
    final f = await pumpVoice(tester);
    await tapMic(tester);
    await tester.tap(find.text('Replay answer'));
    await tester.pumpAndSettle();
    expect(f.output.spoken.length, 2);
  });

  testWidgets('microphone permission denied shows a clear message', (tester) async {
    final f = await pumpVoice(
        tester, input: FakeSpeechInput(initResult: SpeechInitResult.permissionDenied));
    await tapMic(tester);
    expect(find.text('Microphone permission is needed. Please allow it in your phone settings.'),
        findsOneWidget);
    expect(f.api.sent, isEmpty);
  });

  testWidgets('Hindi voice input not installed → honest message in Hindi', (tester) async {
    final f = await pumpVoice(tester,
        language: 'hi', input: FakeSpeechInput(missingLanguages: {'hi'}));
    await tapMic(tester);
    expect(
      find.text('इस डिवाइस पर इस भाषा के लिए आवाज़ इनपुट इंस्टॉल नहीं है। अंग्रेज़ी आज़माएँ या लिखकर पूछें।'),
      findsOneWidget,
    );
    expect(f.api.sent, isEmpty);
  });

  testWidgets('nothing heard → asks to try again, nothing sent', (tester) async {
    final f = await pumpVoice(tester, input: FakeSpeechInput(heard: '   '));
    await tapMic(tester);
    expect(find.text("I didn't hear anything. Tap the microphone and try again."), findsOneWidget);
    expect(f.api.sent, isEmpty);
  });

  testWidgets('voice not available for language → answer stays readable on screen', (tester) async {
    final f = await pumpVoice(tester, output: FakeSpeechOutput(available: false));
    await tapMic(tester);
    expect(find.text('Tape the terminals and keep them apart.'), findsOneWidget);
    expect(find.textContaining('cannot read answers aloud'), findsOneWidget);
    expect(f.output.spoken, isEmpty);
  });

  test('textForSpeech removes the sample-mode label and markdown', () {
    expect(textForSpeech('[Sample mode - not a real AI answer] **Tape** the terminals.'),
        'Tape the terminals.');
  });
}
