import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/chat_models.dart';
import '../../../providers/app_settings_provider.dart';
import '../../../providers/locale_provider.dart';
import '../../../services/chat_api.dart';
import '../../../services/speech/speech_input.dart';
import '../../../services/speech/speech_output.dart';

enum VoicePhase { idle, listening, processing, speaking }

enum VoiceError {
  micPermission,
  notAvailable,
  languageUnavailable,
  noSpeech,
  network,
  aiUnavailable,
  rateLimited,
  unknown,
}

class VoiceState {
  const VoiceState({
    this.phase = VoicePhase.idle,
    this.transcript = '',
    this.turns = const [],
    this.error,
    this.mode,
    this.ttsUnavailable = false,
  });

  final VoicePhase phase;
  final String transcript; // live words while listening
  final List<ChatMessage> turns; // conversation shown as text (text alternative)
  final VoiceError? error;
  final String? mode;
  final bool ttsUnavailable; // phone cannot speak this language → user reads instead

  bool get isSampleMode => mode == 'mock';

  ChatMessage? get lastAnswer {
    for (final m in turns.reversed) {
      if (m.role == ChatRole.assistant) return m;
    }
    return null;
  }

  VoiceState copyWith({
    VoicePhase? phase,
    String? transcript,
    List<ChatMessage>? turns,
    String? mode,
    bool? ttsUnavailable,
  }) =>
      VoiceState(
        phase: phase ?? this.phase,
        transcript: transcript ?? this.transcript,
        turns: turns ?? this.turns,
        error: null, // any new action clears the previous error
        mode: mode ?? this.mode,
        ttsUnavailable: ttsUnavailable ?? this.ttsUnavailable,
      );

  VoiceState withError(VoiceError e) => VoiceState(
        phase: VoicePhase.idle,
        transcript: transcript,
        turns: turns,
        error: e,
        mode: mode,
        ttsUnavailable: ttsUnavailable,
      );
}

/// Microphone → speech-to-text → BinBuddy AI (same backend as the chat) → text-to-speech.
class VoiceController extends Notifier<VoiceState> {
  @override
  VoiceState build() => const VoiceState();

  /// True after the user leaves the voice screen: a late answer is shown but not spoken.
  bool _detached = false;

  SpeechInput get _input => ref.read(speechInputProvider);
  SpeechOutput get _output => ref.read(speechOutputProvider);
  String get _language => ref.read(localeProvider).languageCode;

  /// The big microphone button.
  Future<void> toggleMic() async {
    _detached = false;
    switch (state.phase) {
      case VoicePhase.listening:
        await _input.stop(); // onDone delivers the words
      case VoicePhase.processing:
        return; // wait for the answer
      case VoicePhase.speaking:
        await _output.stop();
        await _startListening();
      case VoicePhase.idle:
        await _startListening();
    }
  }

  Future<void> _startListening() async {
    final init = await _input.initialize();
    if (init != SpeechInitResult.ready) {
      state = state.withError(
        init == SpeechInitResult.permissionDenied ? VoiceError.micPermission : VoiceError.notAvailable,
      );
      return;
    }
    final localeId = await _input.localeIdFor(_language);
    if (_detached) return; // user left the screen while we were preparing the mic
    if (localeId == null) {
      state = state.withError(VoiceError.languageUnavailable);
      return;
    }
    state = state.copyWith(phase: VoicePhase.listening, transcript: '');
    try {
      await _input.listen(
        localeId: localeId,
        onPartial: (text) {
          if (state.phase == VoicePhase.listening) state = state.copyWith(transcript: text);
        },
        onDone: _onHeard,
      );
    } catch (_) {
      state = state.withError(VoiceError.notAvailable);
    }
  }

  void _onHeard(String text) {
    if (state.phase != VoicePhase.listening) return;
    final question = text.trim();
    if (question.isEmpty) {
      state = state.copyWith(transcript: '').withError(VoiceError.noSpeech);
      return;
    }
    _ask(question);
  }

  Future<void> _ask(String question) async {
    state = state.copyWith(phase: VoicePhase.processing, transcript: question);
    try {
      final reply = await ref.read(chatApiProvider).send(
            message: question,
            languageCode: _language,
            history: state.turns,
          );
      state = state.copyWith(
        turns: [...state.turns, reply.userMessage, reply.assistantMessage],
        mode: reply.mode,
        transcript: '',
      );
      if (_detached) {
        state = state.copyWith(phase: VoicePhase.idle);
        return;
      }
      await _speak(reply.assistantMessage.content);
    } on DioException catch (e) {
      state = state.withError(_classify(e));
    }
  }

  Future<void> _speak(String text) async {
    final available = await _output.isLanguageAvailable(_language);
    if (!available) {
      state = state.copyWith(phase: VoicePhase.idle, ttsUnavailable: true);
      return;
    }
    state = state.copyWith(phase: VoicePhase.speaking, ttsUnavailable: false);
    try {
      await _output.speak(
        textForSpeech(text),
        languageCode: _language,
        speed: ref.read(speechSpeedProvider),
      );
    } catch (_) {
      state = state.copyWith(ttsUnavailable: true);
    }
    if (state.phase == VoicePhase.speaking) state = state.copyWith(phase: VoicePhase.idle);
  }

  Future<void> replay() async {
    _detached = false;
    final last = state.lastAnswer;
    if (last == null || state.phase != VoicePhase.idle) return;
    await _speak(last.content);
  }

  Future<void> stopSpeaking() async {
    await _output.stop();
    state = state.copyWith(phase: VoicePhase.idle);
  }

  /// Called when leaving the screen: never keep the mic or voice running.
  Future<void> stopAll() async {
    _detached = true;
    final phase = state.phase;
    if (phase != VoicePhase.listening && phase != VoicePhase.speaking) return; // nothing to stop
    final input = _input;
    final output = _output;
    if (phase == VoicePhase.listening) await input.cancel();
    if (phase == VoicePhase.speaking) await output.stop();
    try {
      state = state.copyWith(phase: VoicePhase.idle, transcript: '');
    } catch (_) {
      // Provider already disposed (app closing): nothing to update.
    }
  }

  void clear() => state = VoiceState(mode: state.mode);

  static VoiceError _classify(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionError:
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.sendTimeout:
        return VoiceError.network;
      default:
        break;
    }
    final code = e.response?.statusCode;
    if (code == 429) return VoiceError.rateLimited;
    if (code == 502 || code == 503) return VoiceError.aiUnavailable;
    return VoiceError.unknown;
  }
}

final voiceControllerProvider =
    NotifierProvider<VoiceController, VoiceState>(VoiceController.new);
