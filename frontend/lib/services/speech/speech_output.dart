import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../../providers/app_settings_provider.dart';

/// Text-to-speech interface. Uses the phone's own voices (free).
abstract class SpeechOutput {
  Future<bool> isLanguageAvailable(String languageCode);

  /// Completes when speaking finishes, fails, or is stopped.
  Future<void> speak(String text, {required String languageCode, required SpeechSpeed speed});

  Future<void> stop();
}

class DeviceSpeechOutput implements SpeechOutput {
  final FlutterTts _tts = FlutterTts();
  Completer<void>? _done;
  bool _handlersSet = false;

  static String _tag(String code) => code == 'hi' ? 'hi-IN' : 'en-IN';

  void _ensureHandlers() {
    if (_handlersSet) return;
    _handlersSet = true;
    _tts.setCompletionHandler(_complete);
    _tts.setErrorHandler((dynamic _) => _complete());
  }

  void _complete() {
    final c = _done;
    _done = null;
    if (c != null && !c.isCompleted) c.complete();
  }

  final Map<String, String?> _tagCache = {};

  /// Finds an installed voice language for 'en' / 'hi' (prefers the Indian variant).
  /// Returns null when the device/browser has no voice for that language.
  /// Browsers load their voice list asynchronously, so on the web we retry briefly.
  Future<String?> _pickTag(String code) async {
    if (_tagCache[code] != null) return _tagCache[code];
    String norm(Object l) => '$l'.toLowerCase().replaceAll('_', '-');
    for (var attempt = 0; attempt < 4; attempt++) {
      List<String> languages = const [];
      try {
        final result = await _tts.getLanguages;
        if (result is List) languages = [for (final l in result) '$l'];
      } catch (_) {}
      if (languages.isNotEmpty) {
        String? found;
        for (final l in languages) {
          if (norm(l) == '$code-in') found = l;
        }
        found ??= languages.where((l) => norm(l) == code || norm(l).startsWith('$code-')).firstOrNull;
        _tagCache[code] = found;
        return found;
      }
      if (!kIsWeb) break;
      await Future<void>.delayed(const Duration(milliseconds: 400));
    }
    // The engine did not list any languages. On phones, try the standard tag;
    // in a browser an empty list means there are no voices at all.
    return kIsWeb ? null : _tag(code);
  }

  @override
  Future<bool> isLanguageAvailable(String languageCode) async =>
      await _pickTag(languageCode) != null;

  /// Rates differ by platform: Android 0.5 = normal; browsers 1.0 = normal.
  static double _rate(SpeechSpeed speed) => switch (speed) {
        SpeechSpeed.slow => kIsWeb ? 0.75 : 0.35,
        SpeechSpeed.normal => kIsWeb ? 1.0 : 0.5,
        SpeechSpeed.fast => kIsWeb ? 1.25 : 0.65,
      };

  @override
  Future<void> speak(String text, {required String languageCode, required SpeechSpeed speed}) async {
    _ensureHandlers();
    await stop();
    final tag = await _pickTag(languageCode) ?? _tag(languageCode);
    final completer = Completer<void>();
    _done = completer;
    await _tts.setLanguage(tag);
    await _tts.setSpeechRate(_rate(speed));
    final result = await _tts.speak(text);
    if (result == 0) _complete(); // engine refused to speak
    // Safety net so the app can never get stuck in "speaking".
    return completer.future.timeout(const Duration(minutes: 3), onTimeout: () {});
  }

  @override
  Future<void> stop() async {
    try {
      await _tts.stop();
    } finally {
      _complete();
    }
  }
}

final speechOutputProvider = Provider<SpeechOutput>((ref) => DeviceSpeechOutput());

/// Text cleaned for reading aloud: drops the "[Sample mode ...]" label and markdown symbols.
String textForSpeech(String text) => text
    .replaceFirst(RegExp(r'^\s*\[[^\]]*\]\s*'), '')
    .replaceAll(RegExp(r'[*#_`>]'), '')
    .trim();
