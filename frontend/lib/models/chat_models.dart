enum ChatRole { user, assistant }

/// A knowledge-base entry the answer was based on.
class ChatSource {
  const ChatSource({required this.id, required this.title, required this.scope, this.cityName});

  final int id;
  final String title;
  final String scope; // "general" | "municipal"
  final String? cityName;

  bool get isMunicipal => scope == 'municipal';

  factory ChatSource.fromJson(Map<String, dynamic> json) => ChatSource(
        id: json['id'] as int,
        title: json['title'] as String? ?? '',
        scope: json['scope'] as String? ?? 'general',
        cityName: json['city_name'] as String?,
      );
}

class ChatMessage {
  const ChatMessage({
    required this.role,
    required this.content,
    required this.createdAt,
    this.inDomain,
    this.sources = const [],
  });

  final ChatRole role;
  final String content;
  final DateTime createdAt;

  /// Set on user messages: false means BinBuddy refused it as off-topic.
  final bool? inDomain;
  final List<ChatSource> sources;

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
        role: json['role'] == 'user' ? ChatRole.user : ChatRole.assistant,
        content: json['content'] as String? ?? '',
        createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ?? DateTime.now(),
        inDomain: json['in_domain'] as bool?,
        sources: [
          for (final s in (json['sources'] as List? ?? const []))
            ChatSource.fromJson(s as Map<String, dynamic>),
        ],
      );

  /// Format the backend expects in `history` (guest mode).
  Map<String, dynamic> toHistoryJson() => {'role': role.name, 'content': content};
}

class ChatReply {
  const ChatReply({
    required this.userMessage,
    required this.assistantMessage,
    required this.mode,
    this.conversationId,
  });

  final ChatMessage userMessage;
  final ChatMessage assistantMessage;
  final String mode; // "mock" = sample answers, not real AI
  final String? conversationId;

  bool get isSampleMode => mode == 'mock';

  factory ChatReply.fromJson(Map<String, dynamic> json) => ChatReply(
        userMessage: ChatMessage.fromJson(json['user_message'] as Map<String, dynamic>),
        assistantMessage: ChatMessage.fromJson(json['assistant_message'] as Map<String, dynamic>),
        mode: json['mode'] as String? ?? 'unknown',
        conversationId: json['conversation_id'] as String?,
      );
}

class ConversationSummary {
  const ConversationSummary({required this.id, required this.title, required this.updatedAt});

  final String id;
  final String title;
  final DateTime updatedAt;

  factory ConversationSummary.fromJson(Map<String, dynamic> json) => ConversationSummary(
        id: json['id'] as String,
        title: json['title'] as String? ?? '',
        updatedAt: DateTime.tryParse(json['updated_at'] as String? ?? '') ?? DateTime.now(),
      );
}
