import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/providers/app_settings_provider.dart';
import '../../core/theme/adban_theme.dart';
import '../../core/widgets/adban_card.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final settings = ref.watch(appSettingsProvider);
    final notifier = ref.read(appSettingsProvider.notifier);

    return Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.settingsTitle, style: theme.textTheme.headlineMedium),
                const SizedBox(height: 20),

                // Appearance & Language navigation tiles
                AdbanCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.palette_outlined),
                        title: Text(l10n.settingsAppearance),
                        subtitle: Text(
                          switch (settings.themePreference) {
                            AppThemePreference.dark => l10n.themeDark,
                            AppThemePreference.light => l10n.themeLight,
                            AppThemePreference.system => l10n.themeSystem,
                          },
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => context.go('/settings/theme'),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.translate_rounded),
                        title: Text(l10n.settingsLanguage),
                        subtitle: Text(
                          '${settings.language.nativeName} (${settings.language.code.toUpperCase()})',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => context.go('/settings/language'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // AI Personality & Banglish Mode
                AdbanCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.settingsPersonality,
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.settingsPersonalityDesc,
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        l10n.settingsProactivity,
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 8),
                      SegmentedButton<ProactivityLevel>(
                        segments: const [
                          ButtonSegment(
                            value: ProactivityLevel.off,
                            label: Text('Off'),
                          ),
                          ButtonSegment(
                            value: ProactivityLevel.balanced,
                            label: Text('Balanced'),
                          ),
                          ButtonSegment(
                            value: ProactivityLevel.proactive,
                            label: Text('Proactive'),
                          ),
                        ],
                        selected: {settings.proactivityLevel},
                        onSelectionChanged: (sel) =>
                            notifier.setProactivity(sel.first),
                      ),
                      const SizedBox(height: 16),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(l10n.settingsBanglishMode),
                        subtitle: Text(l10n.settingsBanglishDesc),
                        value: settings.banglishMode ==
                            BanglishResponseMode.banglaScript,
                        onChanged: (val) => notifier.setBanglishMode(
                          val
                              ? BanglishResponseMode.banglaScript
                              : BanglishResponseMode.matchUser,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Memory & Privacy
                AdbanCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.settingsMemoryPrivacy,
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Auto-Save Non-Sensitive Memories'),
                        value: settings.autoSaveMemory,
                        onChanged: notifier.setAutoSaveMemory,
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Ask Permission Before Sensitive Storage',
                        ),
                        value: settings.askBeforeSensitiveMemory,
                        onChanged: notifier.setAskBeforeSensitiveMemory,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final days in [30, 90, 365])
                            ChoiceChip(
                              label: Text('$days days'),
                              selected: settings.memoryRetentionDays == days,
                              onSelected: (_) =>
                                  notifier.setMemoryRetentionDays(days),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Desktop Safety
                AdbanCard(
                  borderColor: AdbanColors.emerald.withValues(alpha: 0.45),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.verified_user_outlined,
                        color: AdbanColors.emerald,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.settingsSafety,
                              style: theme.textTheme.titleSmall,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              l10n.settingsSafetyDesc,
                              style: theme.textTheme.bodyMedium,
                            ),
                          ],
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
