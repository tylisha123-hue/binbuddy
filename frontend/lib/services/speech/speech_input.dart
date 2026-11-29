import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

enum SpeechInitResult { ready, permissionDenied, notAvailable }

/// Speech-to-text interface. The app uses the phone's own recogniser
/// (free, no API key). A cloud provider (e.g. Sarvam) can implement this later.
abstract class SpeechInput {
  Future<SpeechInitResult> initialize();

  /// Recogniser locale for 'en' / 'hi', or null if not installed on this device.
  Future<String?> localeIdFor(String languageCode);

  /// Starts listening. [onPartial] receives live text; [onDone] is called
  /// exactly once with the final text (possibly empty) when listening ends.
  Future<void> listen({
    required String localeId,
    required void Function(String text) onPartial,
    required void Function(String finalText) onDone,
  });

  /// Stop and deliver what was heard so far (via onDone).
  Future<void> stop();

  /// Stop and discard (onDone is not called).
  Future<void> cancel();
}

class DeviceSpeechInput implements SpeechInput {
  final SpeechToText _stt = SpeechToText();
  bool _ready = false;

  void Function(String)? _onDone;
  String _lastWords = '';

  @override
  Future<SpeechInitResult> initialize() async {
    if (_ready) return SpeechInitResult.ready;
    try {
      _ready = await _stt.initialize(onStatus: _handleStatus, onError: _handleError);
    } catch (_) {
      _ready = false;
    }
    if (_ready) return SpeechInitResult.ready;
    try {
      return await _stt.hasPermission
          ? SpeechInitResult.notAvailable
          : SpeechInitResult.permissionDenied;
    } catch (_) {
      return SpeechInitResult.notAvailable;
    }
  }

  @override
  Future<String?> localeIdFor(String languageCode) async {
    final List<LocaleName> locales;
    try {
      locales = await _stt.locales();
    } catch (_) {
      return null;
    }
    String norm(String id) => id.replaceAll('-', '_').toLowerCase();
    final ids = locales.map((l) => l.localeId).toList();
    if (ids.isEmpty) {
      // Some browsers do not list locales but still accept a language tag.
      return '${languageCode}_IN';
    }
    for (final id in ids) {
      if (norm(id) == '${languageCode}_in') return id; // prefer Indian variant
    }
    for (final id in ids) {
      if (norm(id).startsWith('${languageCode}_') || norm(id) == languageCode) return id;
    }
    return null;
  }

  @override
  Future<void> listen({
    required String localeId,
    required void Function(String text) onPartial,
    required void Function(String finalText) onDone,
  }) async {
    _lastWords = '';
    _onDone = onDone;
    await _stt.listen(
      localeId: localeId,
      listenFor: const Duration(seconds: 30),
      pauseFor: const Duration(seconds: 4),
      onResult: (SpeechRecognitionResult result) {
        _lastWords = result.recognizedWords;
        onPartial(_lastWords);
        if (result.finalResult) _finish();
      },
      listenOptions: SpeechListenOptions(
        partialResults: true,
        cancelOnError: true,
        listenMode: ListenMode.confirmation,
      ),
    );
  }

  @override
  Future<void> stop() => _stt.stop();

  @override
  Future<void> cancel() async {
    _onDone = null;
    await _stt.cancel();
  }

  void _handleStatus(String status) {
    if (status == SpeechToText.doneStatus) _finish();
  }

  void _handleError(SpeechRecognitionError error) => _finish();

  void _finish() {
    final callback = _onDone;
    _onDone = null; // guarantees onDone runs only once per session
    callback?.call(_lastWords);
  }
}

final speechInputProvider = Provider<SpeechInput>((ref) => DeviceSpeechInput());
