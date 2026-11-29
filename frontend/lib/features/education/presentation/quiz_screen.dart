import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../models/learn_models.dart';
import '../../../providers/auth_controller.dart';
import '../../../providers/locale_provider.dart';
import '../../../services/learn_api.dart';
import '../application/learn_providers.dart';

/// One question at a time, big answer buttons, instant feedback, then the score.
class QuizScreen extends ConsumerStatefulWidget {
  const QuizScreen({super.key, required this.slug});

  final String slug;

  @override
  ConsumerState<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends ConsumerState<QuizScreen> {
  Quiz? _quiz;
  bool _loadFailed = false;
  int _index = 0;
  int? _selected;
  AnswerCheck? _check;
  bool _busy = false;
  final Map<int, int> _answers = {};
  QuizResult? _result;

  LearnApi get _api => ref.read(learnApiProvider);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final quiz = await _api.quiz(widget.slug, ref.read(localeProvider).languageCode);
      if (mounted) setState(() => _quiz = quiz);
    } on DioException {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  Future<void> _choose(QuizOption option) async {
    if (_check != null || _busy) return;
    final question = _quiz!.questions[_index];
    setState(() {
      _selected = option.id;
      _busy = true;
    });
    try {
      final check = await _api.check(question.id, option.id);
      _answers[question.id] = option.id;
      if (mounted) setState(() => _check = check);
    } on DioException {
      if (mounted) setState(() => _selected = null);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _next() async {
    final quiz = _quiz!;
    if (_index < quiz.questions.length - 1) {
      setState(() {
        _index++;
        _selected = null;
        _check = null;
      });
      return;
    }
    setState(() => _busy = true);
    try {
      final result = await _api.submit(widget.slug, quiz.languageCode, _answers);
      if (result.passed) await ref.read(localProgressProvider.notifier).markCompleted(widget.slug);
      ref.invalidate(lessonsProvider);
      ref.invalidate(pointsProvider);
      if (mounted) setState(() => _result = result);
    } on DioException {
      // keep the last screen; the user can tap again
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _restart() => setState(() {
        _index = 0;
        _selected = null;
        _check = null;
        _answers.clear();
        _result = null;
      });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final quiz = _quiz;

    Widget body;
    if (_loadFailed) {
      body = Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(l10n.chatErrorNetwork),
          TextButton(
            onPressed: () {
              setState(() => _loadFailed = false);
              _load();
            },
            child: Text(l10n.retry),
          ),
        ]),
      );
    } else if (quiz == null) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_result != null) {
      body = _ResultView(result: _result!, onRetry: _restart);
    } else {
      body = _questionView(l10n, quiz);
    }

    return Scaffold(appBar: AppBar(title: Text(l10n.learnQuizTitle)), body: SafeArea(child: body));
  }

  Widget _questionView(AppLocalizations l10n, Quiz quiz) {
    final textTheme = Theme.of(context).textTheme;
    final q = quiz.questions[_index];
    final check = _check;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(l10n.learnQuestionOf(_index + 1, quiz.questions.length), style: textTheme.bodyMedium),
        const SizedBox(height: 8),
        LinearProgressIndicator(value: (_index + (check != null ? 1 : 0)) / quiz.questions.length),
        const SizedBox(height: 20),
        Text(q.prompt, style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 20),
        for (final option in q.options)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _OptionButton(
              text: option.text,
              state: check == null
                  ? (_selected == option.id ? _OptionState.selected : _OptionState.idle)
                  : option.id == check.correctOptionId
                      ? _OptionState.correct
                      : (option.id == _selected ? _OptionState.wrong : _OptionState.idle),
              onTap: () => _choose(option),
            ),
          ),
        if (check != null) ...[
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: (check.correct ? AppColors.forestGreen : AppColors.error).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(check.correct ? l10n.learnCorrect : l10n.learnWrong,
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: check.correct ? AppColors.forestGreen : AppColors.error,
                    )),
                if (check.explanation != null) ...[
                  const SizedBox(height: 4),
                  Text(check.explanation!, style: textTheme.bodyLarge),
                ],
              ]),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : _next,
            child: Text(_index < quiz.questions.length - 1 ? l10n.nextButton : l10n.learnFinish),
          ),
        ],
      ],
    );
  }
}

enum _OptionState { idle, selected, correct, wrong }

class _OptionButton extends StatelessWidget {
  const _OptionButton({required this.text, required this.state, required this.onTap});

  final String text;
  final _OptionState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (Color border, IconData? icon) = switch (state) {
      _OptionState.correct => (AppColors.forestGreen, Icons.check_circle),
      _OptionState.wrong => (AppColors.error, Icons.cancel),
      _OptionState.selected => (AppColors.forestGreen, null),
      _OptionState.idle => (Colors.black26, null),
    };
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        side: BorderSide(color: border, width: state == _OptionState.idle ? 1 : 3),
        backgroundColor: state == _OptionState.correct
            ? AppColors.forestGreen.withValues(alpha: 0.08)
            : null,
      ),
      child: Row(children: [
        Expanded(child: Text(text, style: const TextStyle(fontSize: 18))),
        if (icon != null) Icon(icon, color: border, size: 28),
      ]),
    );
  }
}

class _ResultView extends ConsumerWidget {
  const _ResultView({required this.result, required this.onRetry});

  final QuizResult result;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final loggedIn = ref.watch(authControllerProvider).isLoggedIn;

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Icon(result.passed ? Icons.emoji_events : Icons.refresh,
            size: 96, color: result.passed ? const Color(0xFFF9A825) : AppColors.forestGreen),
        const SizedBox(height: 16),
        Text(l10n.learnScore(result.score, result.total),
            textAlign: TextAlign.center,
            style: textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Text(result.passed ? l10n.learnPassed : l10n.learnNotPassed,
            textAlign: TextAlign.center, style: textTheme.titleMedium),
        const SizedBox(height: 12),
        if (result.pointsAwarded > 0)
          Text(l10n.learnPointsEarned(result.pointsAwarded),
              textAlign: TextAlign.center,
              style: textTheme.titleMedium?.copyWith(color: AppColors.forestGreen, fontWeight: FontWeight.w700)),
        if (!loggedIn && result.passed)
          Text(l10n.learnLoginForPoints, textAlign: TextAlign.center, style: textTheme.bodyMedium),
        const SizedBox(height: 24),
        if (!result.passed) FilledButton(onPressed: onRetry, child: Text(l10n.retry)),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: () => context.pop(), child: Text(l10n.learnBackToLesson)),
      ],
    );
  }
}
