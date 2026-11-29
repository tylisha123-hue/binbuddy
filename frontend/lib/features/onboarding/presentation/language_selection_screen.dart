import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../providers/locale_provider.dart';
import '../../../routing/app_router.dart';
import '../../../shared/widgets/language_option_tile.dart';

/// First-run language choice. Shown before the introduction so the
/// introduction itself is in the user's language.
class LanguageSelectionScreen extends ConsumerWidget {
  const LanguageSelectionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final current = ref.watch(localeProvider).languageCode;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 16),
              const Icon(Icons.translate, size: 64, color: AppColors.forestGreen),
              const SizedBox(height: 16),
              Text(
                l10n.chooseLanguageTitle,
                textAlign: TextAlign.center,
                style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.chooseLanguageSubtitle,
                textAlign: TextAlign.center,
                style: textTheme.bodyLarge,
              ),
              const SizedBox(height: 28),
              Expanded(
                child: ListView.separated(
                  itemCount: languageOptions.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, i) {
                    final option = languageOptions[i];
                    return LanguageOptionTile(
                      glyph: option.glyph,
                      nativeName: option.nativeName,
                      englishName: option.englishName,
                      selected: option.code == current,
                      onTap: () => ref.read(localeProvider.notifier).setLanguage(option.code),
                    );
                  },
                ),
              ),
              FilledButton(
                onPressed: () => context.go(AppRoutes.onboarding),
                child: Text(l10n.continueButton),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
