import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../models/scan_models.dart';
import '../../../shared/read_aloud.dart';
import '../../../shared/waste_stream_style.dart';
import '../application/scan_controller.dart';
import 'scan_screen.dart';

/// Recognition result: object, material, stream, confidence, explanation,
/// disposal, recycling and separation steps. Or a clarifying question.
class ScanResultScreen extends ConsumerWidget {
  const ScanResultScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scan = ref.watch(scanControllerProvider);
    final result = scan.result;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.scanResultTitle)),
      body: SafeArea(
        child: result == null
            ? Center(child: Text(l10n.scanUnknown))
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (result.isSampleMode)
                    _Box(color: AppColors.softYellow, child: Text(l10n.scanSampleBanner)),
                  if (scan.error != null)
                    _Box(
                      color: AppColors.error.withValues(alpha: 0.1),
                      child: Text(scanErrorText(l10n, scan.error!)),
                    ),
                  if (result.needsClarification)
                    _Clarification(result: result, loading: scan.loading)
                  else
                    _Result(result: result),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () {
                      ref.read(scanControllerProvider.notifier).reset();
                      context.pop();
                    },
                    icon: const Icon(Icons.photo_camera),
                    label: Text(l10n.scanAnother),
                  ),
                  if (!result.needsClarification) ...[
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: () => _report(context, ref, l10n),
                      icon: const Icon(Icons.flag_outlined),
                      label: Text(l10n.scanReport),
                    ),
                  ],
                ],
              ),
      ),
    );
  }

  Future<void> _report(BuildContext context, WidgetRef ref, AppLocalizations l10n) async {
    String? stream;
    final comment = TextEditingController();
    final send = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => Padding(
          padding: EdgeInsets.fromLTRB(
              20, 20, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.scanReportQuestion, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final s in ['wet', 'dry', 'sanitary', 'special_care'])
                  ChoiceChip(
                    label: Text(streamStyle(s, l10n).label),
                    avatar: Icon(streamStyle(s, l10n).icon, size: 18),
                    selected: stream == s,
                    onSelected: (_) => setState(() => stream = s),
                  ),
              ]),
              const SizedBox(height: 12),
              TextField(
                controller: comment,
                maxLength: 500,
                decoration: InputDecoration(labelText: l10n.scanReportComment),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(l10n.scanReportSend),
              ),
            ],
          ),
        ),
      ),
    );
    if (send == true && (stream != null || comment.text.trim().isNotEmpty)) {
      final ok = await ref.read(scanControllerProvider.notifier)
          .report(stream: stream, comment: comment.text);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ok ? l10n.scanReportThanks : l10n.chatErrorUnknown)),
        );
      }
    }
    comment.dispose();
  }
}

class _Clarification extends ConsumerWidget {
  const _Clarification({required this.result, required this.loading});

  final ScanResult result;
  final bool loading;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(Icons.help_outline, size: 64, color: AppColors.forestGreen),
        const SizedBox(height: 8),
        Text(
          result.clarificationQuestion ?? l10n.scanUnknown,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 16),
        if (loading) const Center(child: CircularProgressIndicator()),
        if (!loading)
          for (final option in result.clarificationOptions)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                ),
                onPressed: () => ref.read(scanControllerProvider.notifier).analyze(hint: option),
                child: Text(option, style: const TextStyle(fontSize: 17)),
              ),
            ),
      ],
    );
  }
}

class _Result extends ConsumerWidget {
  const _Result({required this.result});

  final ScanResult result;

  String _spoken(AppLocalizations l10n, StreamStyle style) => [
        result.objectLabel,
        style.label,
        ...result.disposalSteps,
        if (result.recyclingNote != null) result.recyclingNote!,
        ...result.separationSteps,
      ].join('. ');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final style = streamStyle(result.stream, l10n);
    final band = switch (result.confidenceBand) {
      'high' => l10n.scanConfidenceHigh,
      'medium' => l10n.scanConfidenceMedium,
      _ => l10n.scanConfidenceLow,
    };
    final recyclable = switch (result.recyclability) {
      'yes' => l10n.scanRecyclableYes,
      'conditional' => l10n.scanRecyclableMaybe,
      'no' => l10n.scanRecyclableNo,
      _ => null,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Main answer: which bin
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: style.color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: style.color, width: 2),
          ),
          child: Row(children: [
            CircleAvatar(
              radius: 34,
              backgroundColor: style.color,
              child: Icon(style.icon, color: Colors.white, size: 38),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(result.objectLabel,
                    style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(l10n.scanGoesTo(style.label),
                    style: textTheme.titleMedium?.copyWith(color: style.color, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text('${l10n.scanConfidence}: $band', style: textTheme.bodyMedium),
              ]),
            ),
            IconButton(
              tooltip: l10n.readAloud,
              icon: Icon(Icons.volume_up, color: style.color, size: 30),
              onPressed: () => readAloud(context, ref, _spoken(l10n, style)),
            ),
          ]),
        ),
        if (result.needsSeparation)
          _Box(
            color: AppColors.softYellow,
            child: Row(children: [
              const Icon(Icons.call_split),
              const SizedBox(width: 8),
              Expanded(child: Text(l10n.scanNeedsSeparation)),
            ]),
          ),
        if (result.explanation.isNotEmpty) _Section(title: l10n.scanWhy, lines: [result.explanation]),
        if (result.disposalSteps.isNotEmpty)
          _Section(title: l10n.scanHowToDispose, lines: result.disposalSteps, numbered: true),
        if (recyclable != null || result.recyclingNote != null)
          _Section(
            title: l10n.scanRecycling,
            lines: [
              if (recyclable != null) recyclable,
              if (result.recyclingNote != null) result.recyclingNote!,
            ],
          ),
        if (result.separationSteps.isNotEmpty)
          _Section(title: l10n.scanHowToSeparate, lines: result.separationSteps, numbered: true),
        const SizedBox(height: 8),
        Text(l10n.scanLocalRules, style: textTheme.bodySmall),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.lines, this.numbered = false});

  final String title;
  final List<String> lines;
  final bool numbered;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        for (var i = 0; i < lines.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                width: 28,
                child: Text(numbered ? '${i + 1}.' : '•',
                    style: textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700)),
              ),
              Expanded(child: Text(lines[i], style: textTheme.bodyLarge)),
            ]),
          ),
      ]),
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.color, required this.child});

  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 12, bottom: 4),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(14)),
        child: child,
      );
}
