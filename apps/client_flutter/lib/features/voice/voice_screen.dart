import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/providers/app_settings_provider.dart';
import '../../core/theme/adban_theme.dart';
import '../../core/widgets/adban_card.dart';
import '../../core/widgets/intelligence_meta_badge.dart';
import '../../core/widgets/voice_orb.dart';
import '../chat/chat_provider.dart';
import 'voice_provider.dart';

class VoiceScreen extends ConsumerWidget {
  const VoiceScreen({super.key});

  VoiceOrbMode _mapOrbMode(VoiceConversationPhase phase) {
    return switch (phase) {
      VoiceConversationPhase.idle => VoiceOrbMode.idle,
      VoiceConversationPhase.listening => VoiceOrbMode.listening,
      VoiceConversationPhase.thinking => VoiceOrbMode.thinking,
      VoiceConversationPhase.speaking => VoiceOrbMode.speaking,
      VoiceConversationPhase.error => VoiceOrbMode.error,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final settings = ref.watch(appSettingsProvider);
    final session = ref.watch(voiceSessionProvider);
    final controller = ref.read(voiceSessionProvider.notifier);
    final chatState = ref.watch(activeChatProvider);
    final activeChat = ref.watch(activeChatProvider);

    final statusLabel = switch (session.phase) {
      VoiceConversationPhase.idle => l10n.voiceStateIdle,
      VoiceConversationPhase.listening => l10n.voiceStateListening,
      VoiceConversationPhase.thinking => l10n.voiceStateThinking,
      VoiceConversationPhase.speaking => l10n.voiceStateSpeaking,
      VoiceConversationPhase.error => l10n.voiceStateError,
    };

    final transcriptText = session.partialTranscript.isNotEmpty
        ? session.partialTranscript
        : session.finalTranscript;

    return Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 920),
            child: Column(
              children: [
                Text(l10n.voiceTitle, style: theme.textTheme.headlineMedium),
                const SizedBox(height: 6),
                Text(
                  activeChat.conversation != null
                      ? '${l10n.voiceSubtitle} · ${activeChat.conversation!.title}'
                      : l10n.voiceSubtitle,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),

                // Microphone Privacy Indicator
                AdbanStatusPill(
                  label: session.isMicActive
                      ? l10n.voiceMicActive
                      : l10n.voiceMicStandby,
                  color: session.isMicActive
                      ? AdbanColors.emerald
                      : theme.colorScheme.secondary,
                  icon: session.isMicActive
                      ? Icons.mic_rounded
                      : Icons.mic_off_outlined,
                ),
                const SizedBox(height: 24),

                // Animated Voice Orb
                VoiceOrb(
                  mode: _mapOrbMode(session.phase),
                  size: 220,
                  onTap: () {
                    if (session.phase == VoiceConversationPhase.speaking) {
                      controller.interrupt();
                    } else if (session.phase ==
                        VoiceConversationPhase.listening) {
                      controller.stopListening();
                    } else {
                      controller.startListening();
                    }
                  },
                ),
                const SizedBox(height: 14),
                Text(
                  statusLabel,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: session.phase == VoiceConversationPhase.error
                        ? AdbanColors.crimson
                        : theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 20),

                // Functional Voice Controls
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    FilledButton.icon(
                      onPressed:
                          session.phase == VoiceConversationPhase.listening
                          ? null
                          : controller.startListening,
                      icon: const Icon(Icons.mic_rounded, size: 18),
                      label: Text(l10n.voiceStartButton),
                    ),
                    OutlinedButton.icon(
                      onPressed:
                          session.phase == VoiceConversationPhase.listening ||
                              session.phase == VoiceConversationPhase.speaking
                          ? controller.stopListening
                          : null,
                      icon: const Icon(Icons.stop_rounded, size: 18),
                      label: Text(l10n.voiceStopButton),
                    ),
                    OutlinedButton.icon(
                      onPressed: controller.toggleMute,
                      icon: Icon(
                        session.isMuted
                            ? Icons.volume_off_rounded
                            : Icons.volume_up_outlined,
                        size: 18,
                      ),
                      label: Text(
                        session.isMuted
                            ? l10n.voiceUnmuteButton
                            : l10n.voiceMuteButton,
                      ),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AdbanColors.amber,
                      ),
                      onPressed:
                          session.phase == VoiceConversationPhase.speaking ||
                              session.phase ==
                                  VoiceConversationPhase.listening ||
                              session.phase == VoiceConversationPhase.thinking
                          ? controller.interrupt
                          : null,
                      icon: const Icon(Icons.pan_tool_alt_outlined, size: 18),
                      label: Text(l10n.voiceInterruptButton),
                    ),
                  ],
                ),

                if (session.errorMessage != null) ...[
                  const SizedBox(height: 20),
                  AdbanCard(
                    borderColor: AdbanColors.crimson.withValues(alpha: 0.55),
                    backgroundColor: AdbanColors.crimson.withValues(
                      alpha: 0.08,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              color: AdbanColors.crimson,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                session.errorMessage!,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: AdbanColors.crimson,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () => context.go('/chat'),
                              icon: const Icon(Icons.chat_outlined, size: 16),
                              label: Text(l10n.voiceOpenTextFallback),
                            ),
                            TextButton(
                              onPressed: controller.clearError,
                              child: Text(l10n.actionCancel),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 24),

                // Transcript & AI Response Cards (Responsive)
                LayoutBuilder(
                  builder: (context, constraints) {
                    final twoCols = constraints.maxWidth >= 720;
                    final transcriptCard = AdbanCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.voiceTranscriptTitle,
                            style: theme.textTheme.titleSmall,
                          ),
                          const SizedBox(height: 10),
                          Container(
                            width: double.infinity,
                            constraints: const BoxConstraints(minHeight: 86),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              transcriptText.isNotEmpty
                                  ? transcriptText
                                  : l10n.voiceTranscriptPlaceholder,
                              style: transcriptText.isNotEmpty
                                  ? theme.textTheme.bodyLarge
                                  : theme.textTheme.bodyMedium,
                            ),
                          ),
                        ],
                      ),
                    );

                    final replyCard = AdbanCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.voiceReplyTitle,
                            style: theme.textTheme.titleSmall,
                          ),
                          const SizedBox(height: 10),
                          Container(
                            width: double.infinity,
                            constraints: const BoxConstraints(minHeight: 86),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              session.lastReply.isNotEmpty
                                  ? session.lastReply
                                  : l10n.voiceReplyPlaceholder,
                              style: session.lastReply.isNotEmpty
                                  ? theme.textTheme.bodyLarge
                                  : theme.textTheme.bodyMedium,
                            ),
                          ),
                          if (session.lastReply.isNotEmpty &&
                              chatState.lastIntelligenceMeta?.inputMode ==
                                  'voice')
                            IntelligenceMetaBadge(
                              meta: chatState.lastIntelligenceMeta!,
                              hasHistoryContext: chatState.messages.length > 2,
                            ),
                        ],
                      ),
                    );

                    if (!twoCols) {
                      return Column(
                        children: [
                          transcriptCard,
                          const SizedBox(height: 14),
                          replyCard,
                        ],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: transcriptCard),
                        const SizedBox(width: 14),
                        Expanded(child: replyCard),
                      ],
                    );
                  },
                ),

                const SizedBox(height: 18),

                if (chatState.lastMemoryEvents != null &&
                    chatState.lastMemoryEvents!.hasEvents) ...[
                  MemoryEventBanner(
                    events: chatState.lastMemoryEvents!,
                    onOpenMemory: () => context.go('/memory'),
                  ),
                  const SizedBox(height: 10),
                ],

                // Continuous Mode (OFF by default) & Strict 3-Language Selector
                AdbanCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(l10n.voiceContinuousLabel),
                        subtitle: Text(l10n.voiceContinuousHint),
                        value: session.continuousMode,
                        onChanged: controller.setContinuousMode,
                      ),
                      const Divider(height: 20),
                      Text(
                        l10n.settingsLanguage,
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final lang in SupportedLanguage.values)
                            ChoiceChip(
                              label: Text(
                                '${lang.nativeName} (${lang.code.toUpperCase()})',
                              ),
                              selected: settings.language == lang,
                              onSelected: (_) => ref
                                  .read(appSettingsProvider.notifier)
                                  .setLanguage(lang),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
