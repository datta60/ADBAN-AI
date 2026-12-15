import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/providers/app_settings_provider.dart';
import '../../core/theme/adban_theme.dart';
import '../../core/widgets/adban_card.dart';
import '../../core/widgets/voice_orb.dart';

class VoiceScreen extends ConsumerStatefulWidget {
  const VoiceScreen({super.key});

  @override
  ConsumerState<VoiceScreen> createState() => _VoiceScreenState();
}

class _VoiceScreenState extends ConsumerState<VoiceScreen> {
  VoiceOrbMode _orbMode = VoiceOrbMode.idle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final settings = ref.watch(appSettingsProvider);

    final statusLabel = switch (_orbMode) {
      VoiceOrbMode.idle => l10n.voiceStateIdle,
      VoiceOrbMode.listening => l10n.voiceStateListening,
      VoiceOrbMode.thinking => l10n.voiceStateThinking,
      VoiceOrbMode.speaking => l10n.voiceStateSpeaking,
    };

    final sampleTranscript = switch (settings.language) {
      SupportedLanguage.bn =>
        '“আসসালামু আলাইকুম অর্ণব, আজকের শিডিউল আর কাজগুলো গুছিয়ে বলব কি?”',
      SupportedLanguage.hi =>
        '“नमस्ते अर्णब, क्या मैं आज के कार्यों और मीटिंग्स का सारांश सुनाऊँ?”',
      SupportedLanguage.en =>
        '“Good morning, Arnob. Ready to walk through your schedule or analyze a task.”',
    };

    return Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              children: [
                Text(l10n.voiceTitle, style: theme.textTheme.headlineMedium),
                const SizedBox(height: 6),
                Text(
                  l10n.voiceSubtitle,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                AdbanStatusPill(
                  label: l10n.voiceMicIndicator,
                  color: AdbanColors.amber,
                  icon: Icons.mic_off_outlined,
                ),
                const SizedBox(height: 28),

                // Voice Orb
                VoiceOrb(
                  mode: _orbMode,
                  size: 230,
                  onTap: () {
                    setState(() {
                      final nextIndex =
                          (_orbMode.index + 1) % VoiceOrbMode.values.length;
                      _orbMode = VoiceOrbMode.values[nextIndex];
                    });
                  },
                ),
                const SizedBox(height: 16),
                Text(
                  statusLabel,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 20),

                // Preview state controls
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final mode in VoiceOrbMode.values)
                      ChoiceChip(
                        label: Text(
                          mode.name[0].toUpperCase() + mode.name.substring(1),
                        ),
                        selected: _orbMode == mode,
                        onSelected: (_) => setState(() => _orbMode = mode),
                      ),
                  ],
                ),
                const SizedBox(height: 24),

                // Strictly 3-language selector pills
                AdbanCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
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
                      const SizedBox(height: 16),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          sampleTranscript,
                          style: theme.textTheme.bodyLarge,
                        ),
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
