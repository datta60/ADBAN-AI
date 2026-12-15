import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/sample_data.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/providers/app_settings_provider.dart';
import '../../core/theme/adban_theme.dart';
import '../../core/widgets/adban_card.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final settings = ref.watch(appSettingsProvider);

    return Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.profileTitle, style: theme.textTheme.headlineMedium),
                const SizedBox(height: 6),
                Text(l10n.profileSubtitle, style: theme.textTheme.bodyMedium),
                const SizedBox(height: 20),
                AdbanCard(
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 30,
                        backgroundColor:
                            theme.colorScheme.primary.withValues(alpha: 0.16),
                        child: Text(
                          'AD',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Arnob Datta',
                              style: theme.textTheme.headlineSmall,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Local Preview Profile · Auth connects in Phase 2',
                              style: theme.textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                AdbanStatusPill(
                                  label: l10n.brandOrigin,
                                  color: AdbanColors.emerald,
                                ),
                                AdbanStatusPill(
                                  label:
                                      'Primary: ${settings.language.nativeName}',
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                AdbanCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Cross-Platform Devices (Preview)',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 12),
                      for (final device in AdbanSampleData.devices)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            switch (device.platform) {
                              'macOS' => Icons.laptop_mac_rounded,
                              'Web' => Icons.language_rounded,
                              'Windows 11' => Icons.desktop_windows_rounded,
                              _ => Icons.devices_rounded,
                            },
                          ),
                          title: Text(device.name),
                          subtitle: Text('${device.platform} · ${device.status}'),
                          trailing: Text(
                            device.lastActive,
                            style: theme.textTheme.labelMedium,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                AdbanCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Data Ownership & Privacy Controls',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Full JSON data export and permanent account + memory deletion will execute across MongoDB Atlas, object storage, and Firebase Auth starting in Phase 5.',
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 12,
                        runSpacing: 10,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Phase 1 Preview: JSON data export activates in Phase 5.',
                                  ),
                                ),
                              );
                            },
                            icon: const Icon(Icons.download_rounded, size: 18),
                            label: Text(l10n.profileExportData),
                          ),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AdbanColors.crimson,
                              side: const BorderSide(color: AdbanColors.crimson),
                            ),
                            onPressed: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Phase 1 Preview: Account deletion is disabled in local UI preview.',
                                  ),
                                ),
                              );
                            },
                            icon: const Icon(Icons.delete_forever_outlined, size: 18),
                            label: Text(l10n.profileDeleteAccount),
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
