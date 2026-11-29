import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../providers/auth_controller.dart';
import '../../../routing/app_router.dart';

/// Top of the Settings tab: profile and points when logged in,
/// or an invitation to log in (optional) for guests.
class AccountSection extends ConsumerWidget {
  const AccountSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final auth = ref.watch(authControllerProvider);

    if (auth.status == AuthStatus.unknown) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (!auth.isLoggedIn) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                const Icon(Icons.person_outline, size: 36, color: AppColors.forestGreen),
                const SizedBox(width: 12),
                Expanded(child: Text(l10n.profileGuestTitle,
                    style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
              ]),
              const SizedBox(height: 8),
              Text(l10n.authWhy),
              const SizedBox(height: 12),
              FilledButton(onPressed: () => context.push(AppRoutes.login), child: Text(l10n.authLoginButton)),
              const SizedBox(height: 8),
              OutlinedButton(
                  onPressed: () => context.push(AppRoutes.register), child: Text(l10n.authRegisterButton)),
            ],
          ),
        ),
      );
    }

    final user = auth.user!;
    final points = ref.watch(pointsProvider);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: AppColors.freshGreen.withValues(alpha: 0.25),
                child: Text(
                  user.displayName.isNotEmpty ? user.displayName[0].toUpperCase() : '?',
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(user.displayName, style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  if (user.email != null) Text(user.email!, style: textTheme.bodySmall),
                  if (user.isCollector) Text(l10n.profileCollectorBadge, style: textTheme.bodySmall),
                ]),
              ),
            ]),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.softYellow.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(children: [
                const Icon(Icons.stars, color: Color(0xFFF9A825), size: 32),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    points.when(
                      data: (p) => l10n.profilePoints(p?.balance ?? 0),
                      loading: () => l10n.statusChecking,
                      error: (_, _) => l10n.chatErrorNetwork,
                    ),
                    style: textTheme.titleMedium,
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 4),
            Text(l10n.profilePointsNote, style: textTheme.bodySmall),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.history),
              title: Text(l10n.historyTitle),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push(AppRoutes.history),
            ),
            OutlinedButton.icon(
              onPressed: () => ref.read(authControllerProvider.notifier).logout(),
              icon: const Icon(Icons.logout),
              label: Text(l10n.authLogout),
            ),
            TextButton(
              onPressed: () => _confirmDelete(context, ref, l10n),
              child: Text(l10n.authDeleteAccount, style: const TextStyle(color: AppColors.error)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref, AppLocalizations l10n) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.authDeleteAccount),
        content: Text(l10n.authDeleteConfirm),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.authDeleteAccount),
          ),
        ],
      ),
    );
    if (confirmed == true) await ref.read(authControllerProvider.notifier).deleteAccount();
  }
}
