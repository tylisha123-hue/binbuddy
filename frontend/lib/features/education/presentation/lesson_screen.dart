import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../models/learn_models.dart';
import '../../../providers/locale_provider.dart';
import '../../../routing/app_router.dart';
import '../../../services/learn_api.dart';
import '../../../services/speech/speech_output.dart';
import '../../../shared/read_aloud.dart';
import '../application/learn_providers.dart';

class LessonScreen extends ConsumerStatefulWidget {
  const LessonScreen({super.key, required this.slug});

  final String slug;

  @override
  ConsumerState<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends ConsumerState<LessonScreen> {
  late Future<LessonDetail> _lesson;
  late String _language;
  late final SpeechOutput _speech; // read in initState: `ref` must not be used in dispose()

  @override
  void initState() {
    super.initState();
    _speech = ref.read(speechOutputProvider);
    _language = ref.read(localeProvider).languageCode;
    _lesson = ref.read(learnApiProvider).lesson(widget.slug, _language);
  }

  void _reload() => setState(() {
        _lesson = ref.read(learnApiProvider).lesson(widget.slug, _language);
      });

  @override
  void dispose() {
    _speech.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;

    return FutureBuilder<LessonDetail>(
      future: _lesson,
      builder: (context, snap) {
        final lesson = snap.data;
        return Scaffold(
          appBar: AppBar(title: Text(lesson?.title ?? l10n.featureLearnTitle)),
          body: SafeArea(
            child: switch (snap.connectionState) {
              ConnectionState.done when snap.hasError => Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(l10n.chatErrorNetwork),
                    TextButton(onPressed: _reload, child: Text(l10n.retry)),
                  ]),
                ),
              ConnectionState.done when lesson != null => ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    CircleAvatar(
                      radius: 52,
                      backgroundColor: AppColors.softYellow,
                      child: Icon(lessonIcon(lesson.icon), size: 56, color: AppColors.textDark),
                    ),
                    const SizedBox(height: 16),
                    Text(lesson.title,
                        textAlign: TextAlign.center,
                        style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.volume_up),
                      label: Text(l10n.readAloud),
                      onPressed: () => readAloud(context, ref, lesson.audioText ?? lesson.body),
                    ),
                    const SizedBox(height: 16),
                    for (final p in lesson.paragraphs)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Text(p, style: textTheme.bodyLarge?.copyWith(fontSize: 19, height: 1.45)),
                      ),
                    const SizedBox(height: 8),
                    if (lesson.questionCount > 0)
                      FilledButton.icon(
                        icon: const Icon(Icons.quiz),
                        label: Text(l10n.learnStartQuiz),
                        onPressed: () async {
                          await ref.read(speechOutputProvider).stop();
                          if (context.mounted) context.push(AppRoutes.quizPath(lesson.slug));
                        },
                      ),
                  ],
                ),
              _ => const Center(child: CircularProgressIndicator()),
            },
          ),
        );
      },
    );
  }
}
