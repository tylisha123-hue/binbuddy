import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../application/scan_controller.dart';

String scanErrorText(AppLocalizations l10n, ScanError e) => switch (e) {
      ScanError.network => l10n.chatErrorNetwork,
      ScanError.aiUnavailable => l10n.chatErrorAi,
      ScanError.invalidImage => l10n.scanErrorImage,
      ScanError.rateLimited => l10n.chatErrorRateLimit,
      ScanError.unknown => l10n.chatErrorUnknown,
    };

/// Step 1: take or choose a photo, optionally say what it is, then analyse.
class ScanScreen extends ConsumerStatefulWidget {
  const ScanScreen({super.key});

  @override
  ConsumerState<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends ConsumerState<ScanScreen> {
  final _hint = TextEditingController();

  @override
  void dispose() {
    _hint.dispose();
    super.dispose();
  }

  Future<void> _analyze() async {
    await ref.read(scanControllerProvider.notifier).analyze(hint: _hint.text);
    if (!mounted) return;
    if (ref.read(scanControllerProvider).result != null &&
        ref.read(scanControllerProvider).error == null) {
      context.push(AppRoutes.scanResult);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final scan = ref.watch(scanControllerProvider);
    final controller = ref.read(scanControllerProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.featureScanTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (scan.imageBytes == null) ...[
              const SizedBox(height: 12),
              const Icon(Icons.photo_camera_outlined, size: 96, color: AppColors.forestGreen),
              const SizedBox(height: 12),
              Text(l10n.scanIntro, textAlign: TextAlign.center, style: textTheme.titleMedium),
              const SizedBox(height: 8),
              Text(l10n.scanTips, textAlign: TextAlign.center, style: textTheme.bodyMedium),
              const SizedBox(height: 28),
            ] else ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Image.memory(
                  scan.imageBytes!,
                  height: 280,
                  fit: BoxFit.cover,
                  semanticLabel: l10n.scanPhotoLabel,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _hint,
                maxLength: 200,
                decoration: InputDecoration(
                  labelText: l10n.scanHintLabel,
                  hintText: l10n.scanHintExample,
                  counterText: '',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                ),
              ),
              const SizedBox(height: 12),
              if (scan.error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(scanErrorText(l10n, scan.error!),
                      style: const TextStyle(color: AppColors.error)),
                ),
              FilledButton.icon(
                onPressed: scan.loading ? null : _analyze,
                icon: scan.loading
                    ? const SizedBox(
                        width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 3))
                    : const Icon(Icons.search),
                label: Text(scan.loading ? l10n.scanAnalyzing : l10n.scanAnalyze),
              ),
              const SizedBox(height: 20),
            ],
            _SourceButton(
              icon: Icons.photo_camera,
              label: l10n.scanTakePhoto,
              filled: scan.imageBytes == null,
              onTap: scan.loading ? null : () => controller.pick(fromCamera: true),
            ),
            const SizedBox(height: 12),
            _SourceButton(
              icon: Icons.photo_library_outlined,
              label: l10n.scanFromGallery,
              filled: false,
              onTap: scan.loading ? null : () => controller.pick(fromCamera: false),
            ),
            const SizedBox(height: 16),
            Text(l10n.scanPrivacy, textAlign: TextAlign.center, style: textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _SourceButton extends StatelessWidget {
  const _SourceButton({required this.icon, required this.label, required this.filled, this.onTap});

  final IconData icon;
  final String label;
  final bool filled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final child = Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(icon, size: 30),
        const SizedBox(width: 12),
        Text(label, style: const TextStyle(fontSize: 18)),
      ]),
    );
    return filled
        ? FilledButton(onPressed: onTap, child: child)
        : OutlinedButton(onPressed: onTap, child: child);
  }
}
