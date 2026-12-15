import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/data/sample_data.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/providers/app_settings_provider.dart';
import '../../core/theme/adban_theme.dart';
import '../../core/widgets/adban_card.dart';
import '../auth/auth_provider.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'AD';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  Future<void> _showEditProfileDialog(
    BuildContext context,
    WidgetRef ref,
    String currentName,
  ) async {
    final l10n = AppLocalizations.of(context);
    final controller = TextEditingController(text: currentName);
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.authEditProfileButton),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(labelText: l10n.authDisplayNameLabel),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(l10n.actionSave),
          ),
        ],
      ),
    );
    controller.dispose();
    if (saved != null && saved.length >= 2) {
      await ref.read(authProvider.notifier).updateProfile(displayName: saved);
    }
  }

  Future<void> _showChangePasswordDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final l10n = AppLocalizations.of(context);
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final submitted = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.authChangePasswordButton),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: currentCtrl,
              obscureText: true,
              decoration: InputDecoration(
                labelText: l10n.authCurrentPasswordLabel,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: newCtrl,
              obscureText: true,
              decoration: InputDecoration(
                labelText: l10n.authNewPasswordLabel,
                helperText: l10n.authPasswordRuleHint,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.actionSave),
          ),
        ],
      ),
    );
    final cur = currentCtrl.text;
    final next = newCtrl.text;
    currentCtrl.dispose();
    newCtrl.dispose();

    if (submitted == true && cur.isNotEmpty && next.length >= 8) {
      final ok = await ref
          .read(authProvider.notifier)
          .changePassword(currentPassword: cur, newPassword: next);
      if (ok && context.mounted) {
        context.go('/auth/login');
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final settings = ref.watch(appSettingsProvider);
    final auth = ref.watch(authProvider);
    final isAuthenticated =
        auth.status == AuthStatus.authenticated && auth.user != null;
    final displayName = isAuthenticated
        ? auth.user!.displayName
        : 'Arnob Datta';
    final subtitleText = isAuthenticated
        ? auth.user!.email
        : 'Local Preview Profile · Sign in for MongoDB JWT session';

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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 30,
                            backgroundColor: theme.colorScheme.primary
                                .withValues(alpha: 0.16),
                            child: Text(
                              _initials(displayName),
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
                                  displayName,
                                  style: theme.textTheme.headlineSmall,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  subtitleText,
                                  style: theme.textTheme.bodyMedium,
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    AdbanStatusPill(
                                      label: isAuthenticated
                                          ? l10n.authSessionBadge
                                          : l10n.brandOrigin,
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
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: isAuthenticated
                            ? [
                                OutlinedButton.icon(
                                  onPressed: () => _showEditProfileDialog(
                                    context,
                                    ref,
                                    displayName,
                                  ),
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    size: 18,
                                  ),
                                  label: Text(l10n.authEditProfileButton),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () =>
                                      _showChangePasswordDialog(context, ref),
                                  icon: const Icon(
                                    Icons.key_outlined,
                                    size: 18,
                                  ),
                                  label: Text(l10n.authChangePasswordButton),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () async {
                                    await ref
                                        .read(authProvider.notifier)
                                        .logout();
                                    if (context.mounted) {
                                      context.go('/auth/login');
                                    }
                                  },
                                  icon: const Icon(
                                    Icons.logout_rounded,
                                    size: 18,
                                  ),
                                  label: Text(l10n.authLogoutButton),
                                ),
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AdbanColors.amber,
                                  ),
                                  onPressed: () async {
                                    await ref
                                        .read(authProvider.notifier)
                                        .logoutAll();
                                    if (context.mounted) {
                                      context.go('/auth/login');
                                    }
                                  },
                                  icon: const Icon(
                                    Icons.devices_other_rounded,
                                    size: 18,
                                  ),
                                  label: Text(l10n.authLogoutAllButton),
                                ),
                              ]
                            : [
                                FilledButton.icon(
                                  onPressed: () => context.go('/auth/login'),
                                  icon: const Icon(
                                    Icons.login_rounded,
                                    size: 18,
                                  ),
                                  label: Text(l10n.authSignInButton),
                                ),
                              ],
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
                          leading: Icon(switch (device.platform) {
                            'macOS' => Icons.laptop_mac_rounded,
                            'Web' => Icons.language_rounded,
                            'Windows 11' => Icons.desktop_windows_rounded,
                            _ => Icons.devices_rounded,
                          }),
                          title: Text(device.name),
                          subtitle: Text(
                            '${device.platform} · ${device.status}',
                          ),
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
                        'Full JSON data export and permanent account + memory deletion will execute across MongoDB Atlas, object storage, and account sessions starting in Phase 5.',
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
                                    'Phase 1–2 Preview: JSON data export activates in Phase 5.',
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
                              side: const BorderSide(
                                color: AdbanColors.crimson,
                              ),
                            ),
                            onPressed: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Account deletion activates in Phase 5.',
                                  ),
                                ),
                              );
                            },
                            icon: const Icon(
                              Icons.delete_forever_outlined,
                              size: 18,
                            ),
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
