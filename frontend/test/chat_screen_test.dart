import 'package:binbuddy/features/chatbot/presentation/chat_screen.dart';
import 'package:binbuddy/l10n/generated/app_localizations.dart';
import 'package:binbuddy/providers/locale_provider.dart';
import 'package:binbuddy/services/chat_api.dart';
import 'package:binbuddy/services/speech/speech_output.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fakes.dart';

Future<FakeChatApi> pumpChat(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  final sp = await SharedPreferences.getInstance();
  final api = FakeChatApi();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sp),
        chatApiProvider.overrideWithValue(api),
        speechOutputProvider.overrideWithValue(FakeSpeechOutput()),
      ],
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ChatScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return api;
}

void main() {
  testWidgets('suggestion sends a question and shows answer, source and sample banner',
      (tester) async {
    final api = await pumpChat(tester);
    expect(find.text('Where should I throw old batteries?'), findsOneWidget);

    await tester.tap(find.text('Where should I throw old batteries?'));
    await tester.pumpAndSettle();

    expect(api.sent, ['Where should I throw old batteries?']);
    expect(find.text('Tape the terminals and keep them apart.'), findsOneWidget);
    expect(find.text('General guidance · Batteries'), findsOneWidget);
    expect(find.textContaining('Sample mode'), findsOneWidget);
  });

  testWidgets('typed message is sent with previous turns as history', (tester) async {
    final api = await pumpChat(tester);

    await tester.enterText(find.byType(TextField), 'battery?');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'and phones?');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();

    expect(api.sent, ['battery?', 'and phones?']);
    expect(api.historySizes, [0, 2]); // second request carries the first Q + A
  });

  testWidgets('network error shows message and retry resends', (tester) async {
    final api = await pumpChat(tester);
    api.failNext = true;

    await tester.enterText(find.byType(TextField), 'battery?');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();
    expect(find.text('Could not reach the server. Check your connection.'), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(api.sent, ['battery?', 'battery?']);
    expect(find.text('Tape the terminals and keep them apart.'), findsOneWidget);
    expect(find.text('Could not reach the server. Check your connection.'), findsNothing);
  });

  testWidgets('clear button empties the chat', (tester) async {
    await pumpChat(tester);
    await tester.enterText(find.byType(TextField), 'tell me about cricket');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();
    expect(find.text('I can only help with waste.'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.delete_sweep_outlined));
    await tester.pumpAndSettle();
    expect(find.text('I can only help with waste.'), findsNothing);
    expect(find.text('Ask me about waste, recycling or composting'), findsOneWidget);
  });
}
