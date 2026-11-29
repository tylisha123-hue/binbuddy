import 'dart:async';
import 'dart:typed_data';

import 'package:binbuddy/models/chat_models.dart';
import 'package:binbuddy/models/collector_models.dart';
import 'package:binbuddy/models/learn_models.dart';
import 'package:binbuddy/models/scan_models.dart';
import 'package:binbuddy/models/user_models.dart';
import 'package:binbuddy/providers/app_settings_provider.dart';
import 'package:binbuddy/services/auth/auth_api.dart';
import 'package:binbuddy/services/auth/token_storage.dart';
import 'package:binbuddy/services/chat_api.dart';
import 'package:binbuddy/services/collector_api.dart';
import 'package:binbuddy/services/learn_api.dart';
import 'package:binbuddy/services/scan_api.dart';
import 'package:binbuddy/services/speech/speech_input.dart';
import 'package:binbuddy/services/speech/speech_output.dart';
import 'package:dio/dio.dart';

/// Fake backend: no network in tests.
class FakeChatApi extends ChatApi {
  FakeChatApi() : super(Dio());

  final sent = <String>[];
  final historySizes = <int>[];
  final conversationIds = <String?>[];
  bool failNext = false;

  @override
  Future<ChatReply> send({
    required String message,
    required String languageCode,
    required List<ChatMessage> history,
    String? conversationId,
  }) async {
    sent.add(message);
    historySizes.add(history.length);
    conversationIds.add(conversationId);
    if (failNext) {
      failNext = false;
      throw DioException(
        requestOptions: RequestOptions(path: '/api/v1/chat/messages'),
        type: DioExceptionType.connectionError,
      );
    }
    final now = DateTime.now();
    final offTopic = message.contains('cricket');
    return ChatReply(
      mode: 'mock',
      userMessage: ChatMessage(
          role: ChatRole.user, content: message, createdAt: now, inDomain: !offTopic),
      assistantMessage: ChatMessage(
        role: ChatRole.assistant,
        content: offTopic ? 'I can only help with waste.' : 'Tape the terminals and keep them apart.',
        createdAt: now,
        sources: offTopic
            ? const []
            : const [ChatSource(id: 1, title: 'Batteries', scope: 'general')],
      ),
    );
  }
}

/// Fake microphone: "hears" [heard] as soon as listening starts.
class FakeSpeechInput implements SpeechInput {
  FakeSpeechInput({
    this.heard = 'where do old batteries go',
    this.initResult = SpeechInitResult.ready,
    this.missingLanguages = const {},
  });

  String heard;
  SpeechInitResult initResult;
  Set<String> missingLanguages;
  final usedLocales = <String>[];

  @override
  Future<SpeechInitResult> initialize() async => initResult;

  @override
  Future<String?> localeIdFor(String languageCode) async =>
      missingLanguages.contains(languageCode) ? null : '${languageCode}_IN';

  @override
  Future<void> listen({
    required String localeId,
    required void Function(String text) onPartial,
    required void Function(String finalText) onDone,
  }) async {
    usedLocales.add(localeId);
    onPartial(heard);
    scheduleMicrotask(() => onDone(heard));
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> cancel() async {}
}

/// Fake voice: records what would be spoken.
class FakeSpeechOutput implements SpeechOutput {
  FakeSpeechOutput({this.available = true});

  bool available;
  final spoken = <String>[];
  final languages = <String>[];

  @override
  Future<bool> isLanguageAvailable(String languageCode) async => available;

  @override
  Future<void> speak(String text, {required String languageCode, required SpeechSpeed speed}) async {
    spoken.add(text);
    languages.add(languageCode);
  }

  @override
  Future<void> stop() async {}
}

// ---------------- Phase 4–7 fakes ----------------

class FakeImagePicker implements ImagePickerService {
  @override
  Future<PickedImage?> pick({required bool fromCamera}) async =>
      PickedImage(Uint8List.fromList(_tinyPng), fromCamera ? 'camera.png' : 'gallery.png');
}

/// 1x1 transparent PNG so Image.memory can decode it in tests.
const _tinyPng = <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01, 0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
  0x42, 0x60, 0x82,
];

class FakeScanApi extends ScanApi {
  FakeScanApi() : super(Dio());

  final hints = <String?>[];
  final reports = <String?>[];

  @override
  Future<ScanResult> scan({
    required Uint8List bytes,
    required String fileName,
    required String languageCode,
    String? hint,
  }) async {
    hints.add(hint);
    if (hint == null || hint.isEmpty) {
      return const ScanResult(
        id: 'r1', status: 'needs_clarification', mode: 'mock', objectLabel: 'Unknown item',
        clarificationQuestion: 'What is it mainly made of?',
        clarificationOptions: ['Plastic', 'Glass'],
      );
    }
    return const ScanResult(
      id: 'r2', status: 'ok', mode: 'mock', objectLabel: 'Glass bottle or jar',
      materialCode: 'GLASS_BOTTLE', stream: 'dry', confidenceBand: 'high',
      explanation: 'Based on your description.',
      disposalSteps: ['Empty and rinse it.', 'Keep it whole.'],
      recyclability: 'yes', recyclingNote: 'Recyclable when whole and clean.',
    );
  }

  @override
  Future<void> report(String resultId, {String? stream, String? comment}) async => reports.add(stream);
}

class FakeCollectorApi extends CollectorApi {
  FakeCollectorApi() : super(Dio());

  final requests = <String>[];

  @override
  Future<List<City>> cities() async => const [City(id: 1, name: 'Rajkot', state: 'Gujarat')];

  @override
  Future<List<CollectorMaterial>> materials({int? cityId}) async => const [
        CollectorMaterial(code: 'PET_BOTTLE', priceMin: '10.00', priceMax: '18.00', currency: 'INR'),
        CollectorMaterial(code: 'CARDBOARD', priceMin: '6.00', priceMax: '12.00', currency: 'INR'),
      ];

  @override
  Future<Estimate> estimate({
    required String materialCode,
    required String quantityKg,
    required String qualityGrade,
    int? cityId,
  }) async {
    requests.add('$materialCode|$quantityKg|$qualityGrade');
    return Estimate(
      materialCode: materialCode, quantityKg: quantityKg, qualityGrade: qualityGrade,
      priceMin: '10.00', priceMax: '18.00', currency: 'INR', baseMin: '50.00', baseMax: '90.00',
      rewardPoints: 10, rewardPointsPerKg: '2.00', isVerified: false, gradeAdjusted: false,
      gradeMultiplier: '1', notes: const ['sample_price', 'points_not_credited_until_confirmed_sale'],
      source: 'SAMPLE DATA - not a market rate',
    );
  }
}

class FakeLearnApi extends LearnApi {
  FakeLearnApi() : super(Dio());

  Map<int, int>? submitted;

  @override
  Future<List<LessonSummary>> lessons(String languageCode) async => const [
        LessonSummary(slug: 'four-types-of-waste', title: 'The 4 types of household waste',
            summary: 'Wet, dry, sanitary and special care.', icon: 'category', questionCount: 2),
        LessonSummary(slug: 'composting-at-home', title: 'Make compost at home',
            icon: 'compost', questionCount: 2),
      ];

  @override
  Future<LessonDetail> lesson(String slug, String languageCode) async => const LessonDetail(
        slug: 'four-types-of-waste', title: 'The 4 types of household waste', questionCount: 2,
        body: 'In India, homes separate waste into four types.\n\nWet waste: food leftovers.',
        icon: 'category',
      );

  @override
  Future<Quiz> quiz(String slug, String languageCode) async => const Quiz(
        languageCode: 'en', passMark: 2,
        questions: [
          QuizQuestion(1, 'Where do vegetable peels go?', [QuizOption(11, 'Dry waste'), QuizOption(12, 'Wet waste')]),
          QuizQuestion(2, 'Where does a battery go?', [QuizOption(21, 'Special care waste'), QuizOption(22, 'Wet waste')]),
        ],
      );

  @override
  Future<AnswerCheck> check(int questionId, int optionId) async {
    final correct = questionId == 1 ? 12 : 21;
    return AnswerCheck(correct: optionId == correct, correctOptionId: correct, explanation: 'Because.');
  }

  @override
  Future<QuizResult> submit(String slug, String languageCode, Map<int, int> answers) async {
    submitted = Map.of(answers);
    final score = (answers[1] == 12 ? 1 : 0) + (answers[2] == 21 ? 1 : 0);
    return QuizResult(score: score, total: 2, passed: score >= 2, pointsAwarded: 0, stored: false);
  }
}

class FakeAuthApi extends AuthApi {
  FakeAuthApi() : super(Dio(), Dio());

  @override
  Future<TokenPair> login(String email, String password) async {
    if (password != 'recycle123') {
      throw DioException(
        requestOptions: RequestOptions(path: '/login'),
        response: Response(requestOptions: RequestOptions(path: '/login'), statusCode: 401),
      );
    }
    return const TokenPair('access', 'refresh');
  }

  @override
  Future<AppUser> me() async =>
      const AppUser(id: 'u1', displayName: 'Asha', role: 'user', email: 'asha@example.com');

  @override
  Future<PointsSummary> points() async => const PointsSummary(balance: 20, recent: []);

  @override
  Future<void> logout(String refreshToken) async {}
}
