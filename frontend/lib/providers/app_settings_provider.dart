import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'locale_provider.dart';

/// Whether the first-run introduction has been completed. Stored on the device.
class OnboardingNotifier extends Notifier<bool> {
  static const _key = 'onboarding_complete';

  @override
  bool build() => ref.watch(sharedPreferencesProvider).getBool(_key) ?? false;

  Future<void> complete() async {
    await ref.read(sharedPreferencesProvider).setBool(_key, true);
    state = true;
  }

  Future<void> reset() async {
    await ref.read(sharedPreferencesProvider).setBool(_key, false);
    state = false;
  }
}

final onboardingCompleteProvider =
    NotifierProvider<OnboardingNotifier, bool>(OnboardingNotifier.new);

/// Extra text size chosen in Settings, multiplied with the phone's own
/// accessibility font size (so both settings are respected).
class TextScaleNotifier extends Notifier<double> {
  static const _key = 'text_scale';
  static const min = 0.9;
  static const max = 1.6;

  @override
  double build() {
    final saved = ref.watch(sharedPreferencesProvider).getDouble(_key) ?? 1.0;
    return saved.clamp(min, max).toDouble();
  }

  Future<void> setScale(double value) async {
    final v = value.clamp(min, max).toDouble();
    await ref.read(sharedPreferencesProvider).setDouble(_key, v);
    state = v;
  }
}

final textScaleProvider = NotifierProvider<TextScaleNotifier, double>(TextScaleNotifier.new);

/// How fast BinBuddy reads answers aloud.
enum SpeechSpeed { slow, normal, fast }

class SpeechSpeedNotifier extends Notifier<SpeechSpeed> {
  static const _key = 'speech_speed';

  @override
  SpeechSpeed build() {
    final saved = ref.watch(sharedPreferencesProvider).getString(_key);
    return SpeechSpeed.values.firstWhere((s) => s.name == saved, orElse: () => SpeechSpeed.normal);
  }

  Future<void> setSpeed(SpeechSpeed speed) async {
    await ref.read(sharedPreferencesProvider).setString(_key, speed.name);
    state = speed;
  }
}

final speechSpeedProvider =
    NotifierProvider<SpeechSpeedNotifier, SpeechSpeed>(SpeechSpeedNotifier.new);
