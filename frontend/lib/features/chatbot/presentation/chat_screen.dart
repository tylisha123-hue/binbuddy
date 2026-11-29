import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../models/chat_models.dart';
import '../../../providers/auth_controller.dart';
import '../application/chat_controller.dart';
import 'widgets/message_bubble.dart';

/// "Ask BinBuddy" text chat.
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _send([String? text]) async {
    final value = text ?? _input.text;
    if (value.trim().isEmpty) return;
    _input.clear();
    await ref.read(chatControllerProvider.notifier).send(value);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final chat = ref.watch(chatControllerProvider);
    final messages = chat.messages;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.featureAskTitle),
        actions: [
          if (messages.isNotEmpty)
            IconButton(
              tooltip: l10n.chatClear,
              iconSize: 28,
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: () => ref.read(chatControllerProvider.notifier).clear(),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (chat.isSampleMode) _Banner(text: l10n.chatSampleModeBanner),
            Expanded(
              child: messages.isEmpty && !chat.sending
                  ? _EmptyState(
                      onSuggestion: _send,
                      isGuest: !ref.watch(authControllerProvider).isLoggedIn,
                    )
                  : ListView.builder(
                      reverse: true, // newest at the bottom, list sticks to it
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      itemCount: messages.length,
                      itemBuilder: (context, index) {
                        final i = messages.length - 1 - index;
                        final m = messages[i];
                        final refusal = m.role == ChatRole.assistant &&
                            i > 0 &&
                            messages[i - 1].inDomain == false;
                        return MessageBubble(message: m, isRefusal: refusal);
                      },
                    ),
            ),
            if (chat.sending) _TypingIndicator(label: l10n.chatTyping),
            if (chat.error != null)
              _ErrorCard(
                message: switch (chat.error!) {
                  ChatErrorType.network => l10n.chatErrorNetwork,
                  ChatErrorType.aiUnavailable => l10n.chatErrorAi,
                  ChatErrorType.rateLimited => l10n.chatErrorRateLimit,
                  ChatErrorType.unknown => l10n.chatErrorUnknown,
                },
                retryLabel: l10n.retry,
                onRetry: () => ref.read(chatControllerProvider.notifier).retry(),
              ),
            _InputBar(
              controller: _input,
              enabled: !chat.sending,
              hint: l10n.chatInputHint,
              sendLabel: l10n.chatSend,
              onSend: _send,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                l10n.chatDisclaimer,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: AppColors.softYellow,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          const Icon(Icons.info_outline, color: AppColors.textDark),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(color: AppColors.textDark))),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onSuggestion, required this.isGuest});

  final ValueChanged<String> onSuggestion;
  final bool isGuest;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final suggestions = [l10n.chatSuggestion1, l10n.chatSuggestion2, l10n.chatSuggestion3];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const CircleAvatar(
            radius: 44,
            backgroundColor: Color(0x222E7D32),
            child: Icon(Icons.chat_bubble_outline, size: 44, color: AppColors.forestGreen),
          ),
          const SizedBox(height: 16),
          Text(l10n.chatEmptyTitle,
              textAlign: TextAlign.center,
              style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          if (isGuest)
            Text(l10n.chatGuestNote, textAlign: TextAlign.center, style: textTheme.bodyMedium),
          const SizedBox(height: 20),
          for (final s in suggestions)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => onSuggestion(s),
                  icon: const Icon(Icons.lightbulb_outline),
                  label: Align(alignment: Alignment.centerLeft, child: Text(s)),
                  style: OutlinedButton.styleFrom(
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    textStyle: const TextStyle(fontSize: 16),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TypingIndicator extends StatelessWidget {
  const _TypingIndicator({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
        child: Row(
          children: [
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            const SizedBox(width: 12),
            Text(label, style: Theme.of(context).textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.retryLabel, required this.onRetry});

  final String message;
  final String retryLabel;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.error.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.error.withValues(alpha: 0.4)),
        ),
        child: Row(
          children: [
            const Icon(Icons.error_outline, color: AppColors.error),
            const SizedBox(width: 8),
            Expanded(child: Text(message)),
            TextButton(onPressed: onRetry, child: Text(retryLabel)),
          ],
        ),
      ),
    );
  }
}

class _InputBar extends StatelessWidget {
  const _InputBar({
    required this.controller,
    required this.enabled,
    required this.hint,
    required this.sendLabel,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool enabled;
  final String hint;
  final String sendLabel;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              minLines: 1,
              maxLines: 4,
              maxLength: 1000,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => onSend(),
              style: const TextStyle(fontSize: 17),
              decoration: InputDecoration(
                hintText: hint,
                counterText: '',
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            tooltip: sendLabel,
            iconSize: 28,
            constraints: const BoxConstraints(minWidth: 56, minHeight: 56),
            onPressed: enabled ? onSend : null,
            icon: const Icon(Icons.send),
          ),
        ],
      ),
    );
  }
}
