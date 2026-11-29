import 'package:flutter/material.dart';

import '../l10n/generated/app_localizations.dart';

/// Icon, colour and name for each of the four waste streams (used in results).
class StreamStyle {
  const StreamStyle(this.icon, this.color, this.label);

  final IconData icon;
  final Color color;
  final String label;
}

StreamStyle streamStyle(String? stream, AppLocalizations l10n) => switch (stream) {
      'wet' => StreamStyle(Icons.eco, const Color(0xFF2E7D32), l10n.streamWet),
      'dry' => StreamStyle(Icons.inventory_2_outlined, const Color(0xFF1565C0), l10n.streamDry),
      'sanitary' => StreamStyle(Icons.sanitizer_outlined, const Color(0xFFAD1457), l10n.streamSanitary),
      'special_care' =>
        StreamStyle(Icons.warning_amber_rounded, const Color(0xFFE65100), l10n.streamSpecialCare),
      _ => StreamStyle(Icons.help_outline, Colors.grey, l10n.scanUnknown),
    };
