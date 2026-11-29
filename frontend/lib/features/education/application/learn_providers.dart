import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/learn_models.dart';
import '../../../providers/auth_controller.dart';
import '../../../providers/locale_provider.dart';
import '../../../services/learn_api.dart';

/// Lessons completed on this device (guests too). Stored locally.
class LocalProgressNotifier extends Notifier<Set<String>> {
  static const _key = 'completed_lessons';

  @override
  Set<String> build() =>
      (ref.watch(sharedPreferencesProvider).getStringList(_key) ?? const <String>[]).toSet();

  Future<void> markCompleted(String slug) async {
    final next = {...state, slug};
    await ref.read(sharedPreferencesProvider).setStringList(_key, next.toList());
    state = next;
  }
}

final localProgressProvider =
    NotifierProvider<LocalProgressNotifier, Set<String>>(LocalProgressNotifier.new);

final lessonsProvider = FutureProvider.autoDispose<List<LessonSummary>>((ref) {
  final language = ref.watch(localeProvider).languageCode;
  ref.watch(authControllerProvider.select((a) => a.isLoggedIn)); // refresh on login/logout
  return ref.read(learnApiProvider).lessons(language);
});

bool isLessonCompleted(LessonSummary lesson, Set<String> local) =>
    (lesson.completed ?? false) || local.contains(lesson.slug);

IconData lessonIcon(String? key) => switch (key) {
      'category' => Icons.category,
      'recycling' => Icons.recycling,
      'compost' => Icons.yard,
      'water' => Icons.water_drop,
      'autorenew' => Icons.autorenew,
      _ => Icons.school,
    };
