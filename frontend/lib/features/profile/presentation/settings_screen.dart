import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../providers/app_settings_provider.dart';
import '../../../providers/locale_provider.dart';
import '../../../routing/app_router.dart';
import '../../../shared/widgets/language_option_tile.dart';
import 'account_section.dart';

/// Settings: language, text size, show intro again, developer system check.
/// (Account/profile options are added with login in a later phase.)
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final currentLang = ref.watch(localeProvider).languageCode;
    final scale = ref.watch(textScaleProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle), automaticallyImplyLeading: false),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const AccountSection(),
            const SizedBox(height: 24),
            Text(l10n.languageLabel,
                style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            for (final option in languageOptions) ...[
              LanguageOptionTile(
                glyph: option.glyph,
                nativeName: option.nativeName,
                englishName: option.englishName,
                selected: option.code == currentLang,
                onTap: () => ref.read(localeProvider.notifier).setLanguage(option.code),
              ),
              const SizedBox(height: 10),
            ],
            const SizedBox(height: 16),

            Text(l10n.textSizeLabel,
                style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text(l10n.textSizePreview, style: textTheme.bodyLarge),
                    Row(
                      children: [
                        Icon(Icons.text_decrease, semanticLabel: l10n.textSizeSmaller),
                        Expanded(
                          child: Slider(
                            value: scale,
                            min: TextScaleNotifier.min,
                            max: TextScaleNotifier.max,
                            divisions: 7,
                            label: '${(scale * 100).round()}%',
                            onChanged: (v) => ref.read(textScaleProvider.notifier).setScale(v),
                          ),
                        ),
                        Icon(Icons.text_increase, semanticLabel: l10n.textSizeLarger),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            Text(l10n.speechSpeedLabel,
                style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            SegmentedButton<SpeechSpeed>(
              segments: [
                ButtonSegment(value: SpeechSpeed.slow, label: Text(l10n.speechSlow)),
                ButtonSegment(value: SpeechSpeed.normal, label: Text(l10n.speechNormal)),
                ButtonSegment(value: SpeechSpeed.fast, label: Text(l10n.speechFast)),
              ],
              selected: {ref.watch(speechSpeedProvider)},
              onSelectionChanged: (s) => ref.read(speechSpeedProvider.notifier).setSpeed(s.first),
            ),
            const SizedBox(height: 24),

            ListTile(
              minTileHeight: 64,
              leading: const Icon(Icons.replay, size: 28),
              title: Text(l10n.showIntroAgain),
              onTap: () async {
                await ref.read(onboardingCompleteProvider.notifier).reset();
                if (context.mounted) context.go(AppRoutes.language);
              },
            ),
            const Divider(),
            ListTile(
              minTileHeight: 64,
              leading: const Icon(Icons.developer_mode, size: 28),
              title: Text(l10n.systemCheckLink),
              onTap: () => context.push(AppRoutes.systemCheck),
            ),
          ],
        ),
      ),
    );
  }
}
