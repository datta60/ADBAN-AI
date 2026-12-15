import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/providers/app_settings_provider.dart';
import '../../core/widgets/adban_card.dart';

class LanguageSelectorScreen extends ConsumerWidget {
  const LanguageSelectorScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final activeLang = ref.watch(appSettingsProvider).language;

    return Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextButton.icon(
                  onPressed: () => context.go('/settings'),
                  icon: const Icon(Icons.arrow_back_rounded, size: 18),
                  label: Text(l10n.settingsTitle),
                ),
                const SizedBox(height: 8),
                Text(l10n.languageTitle, style: theme.textTheme.headlineMedium),
                const SizedBox(height: 6),
                Text(l10n.languageSubtitle, style: theme.textTheme.bodyMedium),
                const SizedBox(height: 20),
                for (final lang in SupportedLanguage.values) ...[
                  AdbanCard(
                    borderColor: activeLang == lang
                        ? theme.colorScheme.primary
                        : theme.colorScheme.outline,
                    onTap: () => ref
                        .read(appSettingsProvider.notifier)
                        .setLanguage(lang),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          activeLang == lang
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_unchecked_rounded,
                          color: activeLang == lang
                              ? theme.colorScheme.primary
                              : theme.textTheme.bodyMedium?.color,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    '${lang.nativeName} · ${lang.englishName}',
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  const SizedBox(width: 8),
                                  AdbanStatusPill(
                                    label: lang.code.toUpperCase(),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                lang.regionNote,
                                style: theme.textTheme.labelMedium,
                              ),
                              const SizedBox(height: 10),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: theme
                                      .colorScheme.surfaceContainerHighest,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  lang.samplePhrase,
                                  style: theme.textTheme.bodyLarge,
                                ),
                              ),
                            ],
                          ),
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
