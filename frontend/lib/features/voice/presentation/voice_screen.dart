import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../models/chat_models.dart';
import '../../../routing/app_router.dart';
import '../../chatbot/presentation/widgets/message_bubble.dart';
import '../application/voice_controller.dart';

/// "Talk to BinBuddy": one big microphone button, spoken answers,
/// and the whole conversation also shown as text.
class VoiceScreen extends ConsumerStatefulWidget {
  const VoiceScreen({super.key});

  @override
  ConsumerState<VoiceScreen> createState() => _VoiceScreenState();
}

class _VoiceScreenState extends ConsumerState<VoiceScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  late final VoiceController _controller;

  @override
  void initState() {
    super.initState();
    // Read now: `ref` must not be used inside dispose().
    _controller = ref.read(voiceControllerProvider.notifier);
  }

  @override
  void dispose() {
    _pulse.dispose();
    _controller.stopAll(); // leaving the screen stops the mic and the voice
    super.dispose();
  }

  String _errorText(AppLocalizations l10n, VoiceError e) => switch (e) {
        VoiceError.micPermission => l10n.voiceErrorPermission,
        VoiceError.notAvailable => l10n.voiceErrorNotAvailable,
        VoiceError.languageUnavailable => l10n.voiceErrorLanguage,
        VoiceError.noSpeech => l10n.voiceErrorNoSpeech,
        VoiceError.network => l10n.chatErrorNetwork,
        VoiceError.aiUnavailable => l10n.chatErrorAi,
        VoiceError.rateLimited => l10n.chatErrorRateLimit,
        VoiceError.unknown => l10n.chatErrorUnknown,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final voice = ref.watch(voiceControllerProvider);

    // Pulse the microphone only while listening.
    ref.listen(voiceControllerProvider.select((s) => s.phase), (previous, phase) {
      if (phase == VoicePhase.listening) {
        _pulse.repeat(reverse: true);
      } else {
        _pulse.stop();
        _pulse.value = 0;
      }
    });

    final statusText = switch (voice.phase) {
      VoicePhase.idle => l10n.voiceTapToSpeak,
      VoicePhase.listening => l10n.voiceListening,
      VoicePhase.processing => l10n.voiceThinking,
      VoicePhase.speaking => l10n.voiceSpeaking,
    };

    return Scaffold(
      appBar: AppBar(title: Text(l10n.featureTalkTitle)),
      body: SafeArea(
        child: Column(
          children: [
            if (voice.isSampleMode)
              Container(
                width: double.infinity,
                color: AppColors.softYellow,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Text(l10n.chatSampleModeBanner),
              ),

            // Conversation as text (for reading, replaying, accessibility).
            Expanded(
              child: voice.turns.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Icon(Icons.record_voice_over,
                            size: 96, color: AppColors.forestGreen.withValues(alpha: 0.25)),
                      ),
                    )
                  : ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      itemCount: voice.turns.length,
                      itemBuilder: (context, index) {
                        final i = voice.turns.length - 1 - index;
                        final m = voice.turns[i];
                        final refusal = m.role == ChatRole.assistant &&
                            i > 0 &&
                            voice.turns[i - 1].inDomain == false;
                        return MessageBubble(message: m, isRefusal: refusal, showReadAloud: false);
                      },
                    ),
            ),

            if (voice.ttsUnavailable)
              _Notice(text: l10n.voiceTtsUnavailable, icon: Icons.volume_off),
            if (voice.error != null)
              _Notice(
                text: _errorText(l10n, voice.error!),
                icon: Icons.error_outline,
                color: AppColors.error,
              ),

            // Live transcript / status
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 4),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  statusText,
                  textAlign: TextAlign.center,
                  style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            if (voice.transcript.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  '“${voice.transcript}”',
                  textAlign: TextAlign.center,
                  style: textTheme.bodyLarge?.copyWith(fontStyle: FontStyle.italic),
                ),
              ),
            const SizedBox(height: 16),

            _MicButton(
              phase: voice.phase,
              pulse: _pulse,
              label: voice.phase == VoicePhase.listening ? l10n.voiceMicStop : l10n.voiceMicStart,
              onTap: () => ref.read(voiceControllerProvider.notifier).toggleMic(),
            ),
            const SizedBox(height: 16),

            // Secondary controls
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  if (voice.phase == VoicePhase.speaking)
                    FilledButton.tonalIcon(
                      onPressed: () => ref.read(voiceControllerProvider.notifier).stopSpeaking(),
                      icon: const Icon(Icons.stop),
                      label: Text(l10n.voiceStopSpeaking),
                    ),
                  if (voice.phase == VoicePhase.idle && voice.lastAnswer != null)
                    OutlinedButton.icon(
                      onPressed: () => ref.read(voiceControllerProvider.notifier).replay(),
                      icon: const Icon(Icons.replay),
                      label: Text(l10n.voiceReplay),
                    ),
                  OutlinedButton.icon(
                    onPressed: () => context.push(AppRoutes.chat),
                    icon: const Icon(Icons.keyboard),
                    label: Text(l10n.voiceTypeInstead),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MicButton extends StatelessWidget {
  const _MicButton({
    required this.phase,
    required this.pulse,
    required this.label,
    required this.onTap,
  });

  final VoicePhase phase;
  final AnimationController pulse;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final listening = phase == VoicePhase.listening;
    final processing = phase == VoicePhase.processing;
    final color = listening
        ? const Color(0xFFC62828)
        : processing
            ? Colors.grey
            : AppColors.forestGreen;

    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: processing ? null : onTap,
      child: ScaleTransition(
        scale: Tween<double>(begin: 1.0, end: 1.12).animate(pulse),
        child: Material(
          color: color,
          shape: const CircleBorder(),
          elevation: 6,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: processing ? null : onTap,
            child: SizedBox(
              width: 128,
              height: 128,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Icon(listening ? Icons.stop : Icons.mic, size: 64, color: Colors.white),
                  if (processing)
                    const SizedBox(
                      width: 116,
                      height: 116,
                      child: CircularProgressIndicator(strokeWidth: 5, color: Colors.white),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text, required this.icon, this.color = AppColors.textDark});

  final String text;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Icon(icon, color: color),
            const SizedBox(width: 8),
            Expanded(child: Text(text)),
          ],
        ),
      ),
    );
  }
}
