import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../routing/app_router.dart';

/// Honest placeholder for features not built yet. It states which phase will
/// add the feature, so nobody mistakes it for a working function.
class ComingSoonScreen extends StatelessWidget {
  const ComingSoonScreen({
    super.key,
    required this.title,
    required this.icon,
    required this.phase,
    this.showBackButton = true,
  });

  final String title;
  final IconData icon;
  final int phase;
  final bool showBackButton;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text(title), automaticallyImplyLeading: showBackButton),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 56,
                  backgroundColor: AppColors.softYellow,
                  child: Icon(icon, size: 56, color: AppColors.textDark),
                ),
                const SizedBox(height: 24),
                Text(l10n.comingSoonTitle,
                    style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                Text(
                  l10n.comingSoonBody(phase),
                  textAlign: TextAlign.center,
                  style: textTheme.bodyLarge,
                ),
                if (showBackButton) ...[
                  const SizedBox(height: 32),
                  FilledButton.icon(
                    onPressed: () => context.go(AppRoutes.home),
                    icon: const Icon(Icons.home),
                    label: Text(l10n.backToHome),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
