import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/generated/app_localizations.dart';
import '../providers/app_settings_provider.dart';
import '../providers/locale_provider.dart';
import '../services/speech/speech_output.dart';

/// Reads [text] aloud in the app language. If this device or browser has no
/// voice for the language, it says so instead of staying silent.
Future<void> readAloud(BuildContext context, WidgetRef ref, String text) async {
  final output = ref.read(speechOutputProvider);
  final language = ref.read(localeProvider).languageCode;
  final speed = ref.read(speechSpeedProvider);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final unavailable = AppLocalizations.of(context).voiceTtsUnavailable;

  void explain() => messenger?.showSnackBar(SnackBar(content: Text(unavailable)));

  try {
    if (!await output.isLanguageAvailable(language)) {
      explain();
      return;
    }
    await output.speak(textForSpeech(text), languageCode: language, speed: speed);
  } catch (_) {
    explain();
  }
}
