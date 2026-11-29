class LessonSummary {
  const LessonSummary({
    required this.slug,
    required this.title,
    required this.questionCount,
    this.summary,
    this.icon,
    this.completed,
    this.bestScore,
  });

  final String slug;
  final String title;
  final String? summary;
  final String? icon;
  final int questionCount;
  final bool? completed; // null for guests
  final int? bestScore;

  factory LessonSummary.fromJson(Map<String, dynamic> j) => LessonSummary(
        slug: j['slug'] as String,
        title: j['title'] as String? ?? '',
        summary: j['summary'] as String?,
        icon: j['icon'] as String?,
        questionCount: (j['question_count'] as num?)?.toInt() ?? 0,
        completed: j['completed'] as bool?,
        bestScore: (j['best_score'] as num?)?.toInt(),
      );
}

class LessonDetail extends LessonSummary {
  const LessonDetail({
    required super.slug,
    required super.title,
    required super.questionCount,
    required this.body,
    super.summary,
    super.icon,
    super.completed,
    super.bestScore,
    this.audioText,
  });

  final String body;
  final String? audioText;

  List<String> get paragraphs => body.split('\n\n').where((p) => p.trim().isNotEmpty).toList();

  factory LessonDetail.fromJson(Map<String, dynamic> j) {
    final s = LessonSummary.fromJson(j);
    return LessonDetail(
      slug: s.slug,
      title: s.title,
      summary: s.summary,
      icon: s.icon,
      questionCount: s.questionCount,
      completed: s.completed,
      bestScore: s.bestScore,
      body: j['body'] as String? ?? '',
      audioText: j['audio_text'] as String?,
    );
  }
}

class QuizOption {
  const QuizOption(this.id, this.text);

  final int id;
  final String text;
}

class QuizQuestion {
  const QuizQuestion(this.id, this.prompt, this.options);

  final int id;
  final String prompt;
  final List<QuizOption> options;
}

class Quiz {
  const Quiz({required this.languageCode, required this.passMark, required this.questions});

  final String languageCode;
  final int passMark;
  final List<QuizQuestion> questions;

  factory Quiz.fromJson(Map<String, dynamic> j) => Quiz(
        languageCode: j['language_code'] as String? ?? 'en',
        passMark: (j['pass_mark'] as num?)?.toInt() ?? 0,
        questions: [
          for (final q in (j['questions'] as List? ?? const []))
            QuizQuestion(
              (q as Map<String, dynamic>)['id'] as int,
              q['prompt'] as String? ?? '',
              [
                for (final o in (q['options'] as List? ?? const []))
                  QuizOption((o as Map<String, dynamic>)['id'] as int, o['text'] as String? ?? ''),
              ],
            ),
        ],
      );
}

class AnswerCheck {
  const AnswerCheck({required this.correct, required this.correctOptionId, this.explanation});

  final bool correct;
  final int correctOptionId;
  final String? explanation;

  factory AnswerCheck.fromJson(Map<String, dynamic> j) => AnswerCheck(
        correct: j['correct'] as bool? ?? false,
        correctOptionId: j['correct_option_id'] as int,
        explanation: j['explanation'] as String?,
      );
}

class QuizResult {
  const QuizResult({
    required this.score,
    required this.total,
    required this.passed,
    required this.pointsAwarded,
    required this.stored,
  });

  final int score;
  final int total;
  final bool passed;
  final int pointsAwarded;
  final bool stored;

  factory QuizResult.fromJson(Map<String, dynamic> j) => QuizResult(
        score: (j['score'] as num?)?.toInt() ?? 0,
        total: (j['total'] as num?)?.toInt() ?? 0,
        passed: j['passed'] as bool? ?? false,
        pointsAwarded: (j['points_awarded'] as num?)?.toInt() ?? 0,
        stored: j['stored'] as bool? ?? false,
      );
}
