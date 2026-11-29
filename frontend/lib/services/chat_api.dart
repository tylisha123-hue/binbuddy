import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/network/api_client.dart';
import '../models/chat_models.dart';

/// Talks to the chat endpoints.
/// Guests: the app keeps the conversation and sends recent turns as `history`
/// (nothing stored on the server). Logged in: the server stores it; the app
/// sends `conversation_id` to continue a conversation.
class ChatApi {
  ChatApi(this._dio);

  final Dio _dio;

  static const maxHistory = 10;

  Future<ChatReply> send({
    required String message,
    required String languageCode,
    required List<ChatMessage> history,
    String? conversationId,
  }) async {
    final recent = history.length > maxHistory
        ? history.sublist(history.length - maxHistory)
        : history;
    final response = await _dio.post<Map<String, dynamic>>(
      '/api/v1/chat/messages',
      data: {
        'message': message,
        'language_code': languageCode,
        if (conversationId != null) 'conversation_id': conversationId,
        'history': [for (final m in recent) m.toHistoryJson()],
      },
    );
    return ChatReply.fromJson(response.data ?? const {});
  }

  Future<List<ConversationSummary>> conversations() async {
    final r = await _dio.get<List<dynamic>>('/api/v1/chat/conversations');
    return [
      for (final c in r.data ?? const []) ConversationSummary.fromJson(c as Map<String, dynamic>),
    ];
  }

  Future<List<ChatMessage>> conversationMessages(String id) async {
    final r = await _dio.get<Map<String, dynamic>>('/api/v1/chat/conversations/$id');
    return [
      for (final m in (r.data?['messages'] as List? ?? const []))
        ChatMessage.fromJson(m as Map<String, dynamic>),
    ];
  }

  Future<void> deleteConversation(String id) =>
      _dio.delete<void>('/api/v1/chat/conversations/$id');
}

final chatApiProvider = Provider<ChatApi>((ref) => ChatApi(ref.watch(dioProvider)));
