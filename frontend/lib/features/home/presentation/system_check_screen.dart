import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../config/env.dart';
import '../../../core/theme/app_colors.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../providers/locale_provider.dart';
import '../../../services/health_service.dart';

/// Phase 1 screen: proves the phone can reach the FastAPI backend and database,
/// and that English/Hindi switching works. Replaced by the real Home in Phase 2.
class SystemCheckScreen extends ConsumerWidget {
  const SystemCheckScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final health = ref.watch(backendHealthProvider);
    final locale = ref.watch(localeProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.appTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Icon(Icons.recycling, size: 96, color: AppColors.forestGreen,
                semanticLabel: 'BinBuddy'),
            const SizedBox(height: 12),
            Text(
              l10n.welcomeMessage,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 28),

            // Language switch
            Text(l10n.languageLabel, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'en', label: Text('English')),
                ButtonSegment(value: 'hi', label: Text('हिन्दी')),
              ],
              selected: {locale.languageCode},
              onSelectionChanged: (s) =>
                  ref.read(localeProvider.notifier).setLanguage(s.first),
            ),
            const SizedBox(height: 28),

            // Backend status
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.systemCheckTitle,
                        style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 16),
                    ...health.when(
                      loading: () => [
                        _StatusRow(label: l10n.backendLabel, value: l10n.statusChecking,
                            state: _State.checking),
                      ],
                      error: (_, _) => [
                        _StatusRow(label: l10n.backendLabel, value: l10n.statusUnavailable,
                            state: _State.bad),
                        const SizedBox(height: 12),
                        Text(l10n.connectionHelp),
                      ],
                      data: (h) => [
                        _StatusRow(label: l10n.backendLabel, value: l10n.statusConnected,
                            state: _State.ok),
                        _StatusRow(
                          label: l10n.databaseLabel,
                          value: h.isDatabaseOk ? l10n.statusConnected : l10n.statusUnavailable,
                          state: h.isDatabaseOk ? _State.ok : _State.bad,
                        ),
                        _StatusRow(label: l10n.versionLabel, value: h.version,
                            state: _State.info),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text('${l10n.apiAddressLabel}: ${Env.apiBaseUrl}',
                        style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => ref.invalidate(backendHealthProvider),
              icon: const Icon(Icons.refresh),
              label: Text(l10n.retry),
            ),
          ],
        ),
      ),
    );
  }
}

enum _State { ok, bad, checking, info }

class _StatusRow extends StatelessWidget {
  const _StatusRow({required this.label, required this.value, required this.state});

  final String label;
  final String value;
  final _State state;

  @override
  Widget build(BuildContext context) {
    final (IconData icon, Color color) = switch (state) {
      _State.ok => (Icons.check_circle, AppColors.forestGreen),
      _State.bad => (Icons.error, AppColors.error),
      _State.checking => (Icons.hourglass_top, Colors.orange.shade800),
      _State.info => (Icons.info_outline, AppColors.textDark),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(width: 12),
          Expanded(child: Text(label, style: Theme.of(context).textTheme.bodyLarge)),
          Text(value,
              style: Theme.of(context)
                  .textTheme
                  .bodyLarge
                  ?.copyWith(color: color, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
