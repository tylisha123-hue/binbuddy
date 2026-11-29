import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../models/chat_models.dart';
import '../../../routing/app_router.dart';
import '../../../services/chat_api.dart';
import '../application/chat_controller.dart';

final conversationsProvider = FutureProvider.autoDispose<List<ConversationSummary>>(
  (ref) => ref.read(chatApiProvider).conversations(),
);

/// Saved conversations (logged-in users).
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final conversations = ref.watch(conversationsProvider);
    final dateFormat = DateFormat.yMMMd(Localizations.localeOf(context).languageCode).add_jm();

    return Scaffold(
      appBar: AppBar(title: Text(l10n.historyTitle)),
      body: conversations.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(l10n.chatErrorNetwork, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => ref.invalidate(conversationsProvider),
                child: Text(l10n.retry),
              ),
            ]),
          ),
        ),
        data: (items) => items.isEmpty
            ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(l10n.historyEmpty)))
            : ListView.separated(
                itemCount: items.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final c = items[i];
                  return ListTile(
                    minTileHeight: 64,
                    leading: const Icon(Icons.chat_bubble_outline),
                    title: Text(c.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                    subtitle: Text(dateFormat.format(c.updatedAt.toLocal())),
                    trailing: IconButton(
                      tooltip: l10n.historyDelete,
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        await ref.read(chatApiProvider).deleteConversation(c.id);
                        ref.invalidate(conversationsProvider);
                      },
                    ),
                    onTap: () async {
                      final messages = await ref.read(chatApiProvider).conversationMessages(c.id);
                      ref.read(chatControllerProvider.notifier).openConversation(c.id, messages);
                      if (context.mounted) context.push(AppRoutes.chat);
                    },
                  );
                },
              ),
      ),
    );
  }
}
