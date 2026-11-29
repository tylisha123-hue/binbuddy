import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../../shared/widgets/feature_card.dart';
import 'widgets/waste_streams_card.dart';

/// Home dashboard: one large card per main feature, then a quick reminder
/// of the four waste types.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.recycling, color: AppColors.forestGreen, size: 30),
            const SizedBox(width: 8),
            Text(l10n.appTitle, style: const TextStyle(fontWeight: FontWeight.w800)),
          ],
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.homeGreeting,
                  style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 16),
              FeatureCard(
                icon: Icons.chat_bubble_outline,
                title: l10n.featureAskTitle,
                subtitle: l10n.featureAskSubtitle,
                color: AppColors.forestGreen,
                onTap: () => context.push(AppRoutes.chat),
              ),
              const SizedBox(height: 12),
              FeatureCard(
                icon: Icons.photo_camera_outlined,
                title: l10n.featureScanTitle,
                subtitle: l10n.featureScanSubtitle,
                color: const Color(0xFF00897B),
                onTap: () => context.push(AppRoutes.scan),
              ),
              const SizedBox(height: 12),
              FeatureCard(
                icon: Icons.mic_none,
                title: l10n.featureTalkTitle,
                subtitle: l10n.featureTalkSubtitle,
                color: const Color(0xFF0277BD),
                onTap: () => context.push(AppRoutes.voice),
              ),
              const SizedBox(height: 12),
              FeatureCard(
                icon: Icons.scale_outlined,
                title: l10n.featureCollectorTitle,
                subtitle: l10n.featureCollectorSubtitle,
                color: const Color(0xFF6D4C41),
                onTap: () => context.push(AppRoutes.collector),
              ),
              const SizedBox(height: 12),
              FeatureCard(
                icon: Icons.school_outlined,
                title: l10n.featureLearnTitle,
                subtitle: l10n.featureLearnSubtitle,
                color: const Color(0xFFF9A825),
                onTap: () => context.go(AppRoutes.learn),
              ),
              const SizedBox(height: 24),
              const WasteStreamsCard(),
            ],
          ),
        ),
      ),
    );
  }
}
