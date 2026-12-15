import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/providers/app_settings_provider.dart';
import '../../core/theme/adban_theme.dart';
import '../../core/widgets/adban_card.dart';

class ThemeSelectorScreen extends ConsumerWidget {
  const ThemeSelectorScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final activeTheme = ref.watch(appSettingsProvider).themePreference;

    final options = [
      (
        pref: AppThemePreference.dark,
        title: l10n.themeDark,
        desc: 'Deep obsidian canvas with high-contrast cyan & indigo accents.',
        bgPreview: AdbanColors.darkBg,
        cardPreview: AdbanColors.darkSurface,
        accentPreview: AdbanColors.darkPrimary,
        textPreview: AdbanColors.darkTextPrimary,
      ),
      (
        pref: AppThemePreference.light,
        title: l10n.themeLight,
        desc: 'Crisp daylight surface with clear borders and accessible ink.',
        bgPreview: AdbanColors.lightBg,
        cardPreview: AdbanColors.lightSurface,
        accentPreview: AdbanColors.lightPrimary,
        textPreview: AdbanColors.lightTextPrimary,
      ),
      (
        pref: AppThemePreference.system,
        title: l10n.themeSystem,
        desc: 'Automatically adapts to your OS dark or light preference.',
        bgPreview: AdbanColors.darkSurfaceElevated,
        cardPreview: AdbanColors.lightSurface,
        accentPreview: AdbanColors.darkSecondary,
        textPreview: AdbanColors.lightTextPrimary,
      ),
    ];

    return Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextButton.icon(
                  onPressed: () => context.go('/settings'),
                  icon: const Icon(Icons.arrow_back_rounded, size: 18),
                  label: Text(l10n.settingsTitle),
                ),
                const SizedBox(height: 8),
                Text(l10n.themeTitle, style: theme.textTheme.headlineMedium),
                const SizedBox(height: 6),
                Text(l10n.themeSubtitle, style: theme.textTheme.bodyMedium),
                const SizedBox(height: 20),
                for (final opt in options) ...[
                  AdbanCard(
                    borderColor: activeTheme == opt.pref
                        ? theme.colorScheme.primary
                        : theme.colorScheme.outline,
                    onTap: () => ref
                        .read(appSettingsProvider.notifier)
                        .setThemePreference(opt.pref),
                    child: Row(
                      children: [
                        Container(
                          width: 84,
                          height: 60,
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: opt.bgPreview,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: theme.colorScheme.outline,
                            ),
                          ),
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: opt.cardPreview,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  width: 26,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    color: opt.accentPreview,
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                ),
                                Container(
                                  width: 44,
                                  height: 4,
                                  decoration: BoxDecoration(
                                    color: opt.textPreview.withValues(
                                      alpha: 0.5,
                                    ),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                opt.title,
                                style: theme.textTheme.titleMedium,
                              ),
                              const SizedBox(height: 4),
                              Text(opt.desc, style: theme.textTheme.bodyMedium),
                            ],
                          ),
                        ),
                        Icon(
                          activeTheme == opt.pref
                              ? Icons.check_circle_rounded
                              : Icons.circle_outlined,
                          color: activeTheme == opt.pref
                              ? theme.colorScheme.primary
                              : theme.colorScheme.outline,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
