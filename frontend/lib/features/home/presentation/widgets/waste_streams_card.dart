import 'package:flutter/material.dart';

import '../../../../l10n/generated/app_localizations.dart';

/// Quick reminder of the four source-segregation types
/// (India's Solid Waste Management Rules, 2026).
class WasteStreamsCard extends StatelessWidget {
  const WasteStreamsCard({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;

    final streams = [
      (Icons.eco, const Color(0xFF2E7D32), l10n.streamWet, l10n.streamWetExamples),
      (Icons.inventory_2_outlined, const Color(0xFF1565C0), l10n.streamDry,
          l10n.streamDryExamples),
      (Icons.sanitizer_outlined, const Color(0xFFAD1457), l10n.streamSanitary,
          l10n.streamSanitaryExamples),
      (Icons.warning_amber_rounded, const Color(0xFFE65100), l10n.streamSpecialCare,
          l10n.streamSpecialCareExamples),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.streamsTitle,
                style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            for (final (icon, color, name, examples) in streams)
              MergeSemantics(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: color.withValues(alpha: 0.15),
                        child: Icon(icon, color: color, size: 26),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(name,
                                style: textTheme.bodyLarge
                                    ?.copyWith(fontWeight: FontWeight.w700, color: color)),
                            Text(examples, style: textTheme.bodyMedium),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
