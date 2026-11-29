import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Overridden in main.dart with the real SharedPreferences instance.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('sharedPreferencesProvider must be overridden'),
);

/// Only languages that are actually translated. Add a code here ONLY after
/// its ARB file is complete and reviewed by a native speaker.
const supportedLanguageCodes = ['en', 'hi'];

class LocaleNotifier extends Notifier<Locale> {
  static const _storageKey = 'language_code';

  @override
  Locale build() {
    final saved = ref.watch(sharedPreferencesProvider).getString(_storageKey);
    final code = supportedLanguageCodes.contains(saved) ? saved! : 'en';
    return Locale(code);
  }

  Future<void> setLanguage(String code) async {
    if (!supportedLanguageCodes.contains(code)) return;
    await ref.read(sharedPreferencesProvider).setString(_storageKey, code);
    state = Locale(code);
  }
}

final localeProvider = NotifierProvider<LocaleNotifier, Locale>(LocaleNotifier.new);
