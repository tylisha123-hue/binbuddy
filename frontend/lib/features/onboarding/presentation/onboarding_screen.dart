import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../providers/app_settings_provider.dart';
import '../../../routing/app_router.dart';

class _IntroPage {
  const _IntroPage(this.icon, this.color, this.title, this.body);

  final IconData icon;
  final Color color;
  final String title;
  final String body;
}

/// Three-page introduction with big icons and one short sentence each.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _controller = PageController();
  int _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await ref.read(onboardingCompleteProvider.notifier).complete();
    if (mounted) context.go(AppRoutes.home);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;

    final pages = [
      _IntroPage(Icons.photo_camera, AppColors.forestGreen, l10n.onboardingScanTitle,
          l10n.onboardingScanBody),
      _IntroPage(Icons.record_voice_over, const Color(0xFF0277BD), l10n.onboardingAskTitle,
          l10n.onboardingAskBody),
      _IntroPage(Icons.school, const Color(0xFFF9A825), l10n.onboardingLearnTitle,
          l10n.onboardingLearnBody),
    ];
    final isLast = _index == pages.length - 1;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: TextButton(
                  onPressed: _finish,
                  style: TextButton.styleFrom(minimumSize: const Size(64, 48)),
                  child: Text(l10n.skipButton, style: const TextStyle(fontSize: 18)),
                ),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: pages.length,
                onPageChanged: (i) => setState(() => _index = i),
                itemBuilder: (context, i) {
                  final page = pages[i];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircleAvatar(
                          radius: 88,
                          backgroundColor: page.color.withValues(alpha: 0.15),
                          child: Icon(page.icon, size: 96, color: page.color),
                        ),
                        const SizedBox(height: 32),
                        Text(
                          page.title,
                          textAlign: TextAlign.center,
                          style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 12),
                        Text(page.body, textAlign: TextAlign.center, style: textTheme.bodyLarge),
                      ],
                    ),
                  );
                },
              ),
            ),
            Semantics(
              label: l10n.onboardingPageLabel(_index + 1, pages.length),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < pages.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      margin: const EdgeInsets.symmetric(horizontal: 5),
                      width: i == _index ? 28 : 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: i == _index ? AppColors.forestGreen : Colors.black26,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: isLast
                      ? _finish
                      : () => _controller.nextPage(
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeOut,
                          ),
                  child: Text(isLast ? l10n.getStartedButton : l10n.nextButton),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
