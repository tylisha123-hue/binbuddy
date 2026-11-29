import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/chat_models.dart';
import '../../../providers/auth_controller.dart';
import '../../../providers/locale_provider.dart';
import '../../../services/chat_api.dart';

enum ChatErrorType { network, aiUnavailable, rateLimited, unknown }

class ChatState {
  const ChatState({
    this.messages = const [],
    this.sending = false,
    this.error,
    this.failedText,
    this.mode,
    this.conversationId,
  });

  final List<ChatMessage> messages;
  final bool sending;
  final ChatErrorType? error;
  final String? failedText; // text to resend on "Try again"
  final String? mode; // known after the first reply
  final String? conversationId; // set when the server stores the chat (logged in)

  bool get isSampleMode => mode == 'mock';
}

class ChatController extends Notifier<ChatState> {
  @override
  ChatState build() {
    // Logging in or out starts a fresh conversation.
    ref.listen(authControllerProvider.select((a) => a.isLoggedIn), (previous, next) {
      if (previous != next) state = ChatState(mode: state.mode);
    });
    return const ChatState();
  }

  Future<void> send(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || state.sending) return;

    final history = state.messages;
    final pending = ChatMessage(role: ChatRole.user, content: trimmed, createdAt: DateTime.now());
    final conversationId = state.conversationId;
    state = ChatState(
      messages: [...history, pending],
      sending: true,
      mode: state.mode,
      conversationId: conversationId,
    );

    try {
      final reply = await ref.read(chatApiProvider).send(
            message: trimmed,
            languageCode: ref.read(localeProvider).languageCode,
            history: history,
            conversationId: conversationId,
          );
      state = ChatState(
        messages: [...history, reply.userMessage, reply.assistantMessage],
        mode: reply.mode,
        conversationId: reply.conversationId,
      );
    } on DioException catch (e) {
      // Remove the unsent message; keep it for "Try again".
      state = ChatState(
        messages: history,
        error: _classify(e),
        failedText: trimmed,
        mode: state.mode,
        conversationId: conversationId,
      );
    }
  }

  Future<void> retry() async {
    final text = state.failedText;
    if (text != null) await send(text);
  }

  void clear() => state = ChatState(mode: state.mode);

  /// Continue a saved conversation from the history screen.
  void openConversation(String id, List<ChatMessage> messages) =>
      state = ChatState(messages: messages, mode: state.mode, conversationId: id);

  static ChatErrorType _classify(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionError:
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.sendTimeout:
        return ChatErrorType.network;
      default:
        break;
    }
    final code = e.response?.statusCode;
    if (code == 429) return ChatErrorType.rateLimited;
    if (code == 502 || code == 503) return ChatErrorType.aiUnavailable;
    return ChatErrorType.unknown;
  }
}

final chatControllerProvider =
    NotifierProvider<ChatController, ChatState>(ChatController.new);
