import 'package:binbuddy/features/voice/application/voice_controller.dart';
import 'package:binbuddy/providers/locale_provider.dart';
import 'package:binbuddy/services/chat_api.dart';
import 'package:binbuddy/services/speech/speech_input.dart';
import 'package:binbuddy/services/speech/speech_output.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fakes.dart';

class _CountingInput extends FakeSpeechInput {
  int listens = 0;

  @override
  Future<void> listen({
    required String localeId,
    required void Function(String text) onPartial,
    required void Function(String finalText) onDone,
  }) {
    listens++;
    return super.listen(localeId: localeId, onPartial: onPartial, onDone: onDone);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('leaving right after tapping the mic: microphone never opens, nothing spoken', () async {
    SharedPreferences.setMockInitialValues({});
    final sp = await SharedPreferences.getInstance();
    final output = FakeSpeechOutput();
    final input = _CountingInput();
    final container = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(sp),
      chatApiProvider.overrideWithValue(FakeChatApi()),
      speechInputProvider.overrideWithValue(input),
      speechOutputProvider.overrideWithValue(output),
    ]);
    addTearDown(container.dispose);
    final controller = container.read(voiceControllerProvider.notifier);

    final pending = controller.toggleMic(); // starts listening; fake hears immediately
    await controller.stopAll(); // user leaves the screen
    await pending;
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    final state = container.read(voiceControllerProvider);
    expect(input.listens, 0);
    expect(output.spoken, isEmpty);
    expect(state.phase, VoicePhase.idle);
  });
}
