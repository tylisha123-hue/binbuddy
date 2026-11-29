import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../application/learn_providers.dart';

/// Education Hub: list of lessons with progress.
class LearnTabScreen extends ConsumerWidget {
  const LearnTabScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final lessons = ref.watch(lessonsProvider);
    final local = ref.watch(localProgressProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.featureLearnTitle), automaticallyImplyLeading: false),
      body: SafeArea(
        child: lessons.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(l10n.chatErrorNetwork),
              const SizedBox(height: 8),
              FilledButton(onPressed: () => ref.invalidate(lessonsProvider), child: Text(l10n.retry)),
            ]),
          ),
          data: (items) {
            final done = items.where((l) => isLessonCompleted(l, local)).length;
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(l10n.learnProgress(done, items.length),
                    style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: items.isEmpty ? 0 : done / items.length,
                    minHeight: 12,
                  ),
                ),
                const SizedBox(height: 16),
                for (final lesson in items)
                  Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      minTileHeight: 88,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      leading: CircleAvatar(
                        radius: 28,
                        backgroundColor: AppColors.softYellow,
                        child: Icon(lessonIcon(lesson.icon), size: 30, color: AppColors.textDark),
                      ),
                      title: Text(lesson.title,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
                      subtitle: lesson.summary == null ? null : Text(lesson.summary!),
                      trailing: isLessonCompleted(lesson, local)
                          ? Icon(Icons.check_circle, color: AppColors.forestGreen, size: 32,
                              semanticLabel: l10n.learnCompleted)
                          : const Icon(Icons.chevron_right, size: 30),
                      onTap: () => context.push(AppRoutes.lessonPath(lesson.slug)),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
