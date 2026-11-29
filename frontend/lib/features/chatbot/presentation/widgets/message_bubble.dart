import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../../models/chat_models.dart';
import '../../../../shared/read_aloud.dart';

class MessageBubble extends ConsumerWidget {
  const MessageBubble({
    super.key,
    required this.message,
    this.isRefusal = false,
    this.showReadAloud = true,
  });

  final ChatMessage message;

  /// Assistant reply to an off-topic question (shown in a softer style).
  final bool isRefusal;

  /// Speaker button on BinBuddy's answers (hidden on the voice screen, which speaks itself).
  final bool showReadAloud;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final isUser = message.role == ChatRole.user;
    final textStyle = Theme.of(context).textTheme.bodyLarge?.copyWith(
          color: isUser ? Colors.white : AppColors.textDark,
          height: 1.35,
        );

    final background = isUser
        ? AppColors.forestGreen
        : isRefusal
            ? AppColors.softYellow.withValues(alpha: 0.6)
            : Colors.white;

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.84),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(18),
              topRight: const Radius.circular(18),
              bottomLeft: Radius.circular(isUser ? 18 : 4),
              bottomRight: Radius.circular(isUser ? 4 : 18),
            ),
            boxShadow: isUser
                ? null
                : const [BoxShadow(color: Colors.black12, blurRadius: 3, offset: Offset(0, 1))],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!isUser)
                Row(
                  children: [
                    const Icon(Icons.recycling, size: 18, color: AppColors.forestGreen),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(l10n.appTitle,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, color: AppColors.forestGreen)),
                    ),
                    if (showReadAloud)
                      IconButton(
                        tooltip: l10n.readAloud,
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.volume_up, color: AppColors.forestGreen),
                        onPressed: () => readAloud(context, ref, message.content),
                      ),
                  ],
                ),
              isUser
                  ? Text(message.content, style: textStyle)
                  : SelectableText(message.content, style: textStyle),
              if (message.sources.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [for (final s in message.sources) _SourceTag(source: s)],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Shows whether advice is general guidance or a specific city's rule.
class _SourceTag extends StatelessWidget {
  const _SourceTag({required this.source});

  final ChatSource source;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final local = source.isMunicipal;
    final label = local ? l10n.sourceLocal(source.cityName ?? '') : l10n.sourceGeneral;
    final color = local ? const Color(0xFF0277BD) : AppColors.forestGreen;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(local ? Icons.location_city : Icons.public, size: 16, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              '$label · ${source.title}',
              style: TextStyle(fontSize: 13, color: color, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
