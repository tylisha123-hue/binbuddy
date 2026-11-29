import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/network/api_client.dart';
import '../models/learn_models.dart';

class LearnApi {
  LearnApi(this._dio);

  final Dio _dio;

  Future<List<LessonSummary>> lessons(String languageCode) async {
    final r = await _dio.get<List<dynamic>>('/api/v1/learn/lessons',
        queryParameters: {'language': languageCode});
    return [for (final l in r.data ?? const []) LessonSummary.fromJson(l as Map<String, dynamic>)];
  }

  Future<LessonDetail> lesson(String slug, String languageCode) async {
    final r = await _dio.get<Map<String, dynamic>>('/api/v1/learn/lessons/$slug',
        queryParameters: {'language': languageCode});
    return LessonDetail.fromJson(r.data!);
  }

  Future<Quiz> quiz(String slug, String languageCode) async {
    final r = await _dio.get<Map<String, dynamic>>('/api/v1/learn/lessons/$slug/quiz',
        queryParameters: {'language': languageCode});
    return Quiz.fromJson(r.data!);
  }

  Future<AnswerCheck> check(int questionId, int optionId) async {
    final r = await _dio.post<Map<String, dynamic>>('/api/v1/learn/quiz/check',
        data: {'question_id': questionId, 'option_id': optionId});
    return AnswerCheck.fromJson(r.data!);
  }

  Future<QuizResult> submit(String slug, String languageCode, Map<int, int> answers) async {
    final r = await _dio.post<Map<String, dynamic>>('/api/v1/learn/lessons/$slug/quiz', data: {
      'language_code': languageCode,
      'answers': [
        for (final e in answers.entries) {'question_id': e.key, 'option_id': e.value},
      ],
    });
    return QuizResult.fromJson(r.data!);
  }
}

final learnApiProvider = Provider<LearnApi>((ref) => LearnApi(ref.watch(dioProvider)));
