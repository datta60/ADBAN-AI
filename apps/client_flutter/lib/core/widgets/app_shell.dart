import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../constants/app_constants.dart';
import '../l10n/app_localizations.dart';
import '../providers/app_settings_provider.dart';
import '../theme/adban_theme.dart';
import 'adban_card.dart';
import 'adban_logo.dart';

class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.currentPath, required this.child});

  final String currentPath;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(appSettingsProvider);
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 960;
    final isMedium = width >= 640 && width < 960;

    final navItems = [
      (
        path: '/dashboard',
        label: l10n.navDashboard,
        icon: Icons.space_dashboard_outlined,
        activeIcon: Icons.space_dashboard,
      ),
      (
        path: '/chat',
        label: l10n.navChat,
        icon: Icons.chat_bubble_outline_rounded,
        activeIcon: Icons.chat_bubble_rounded,
      ),
      (
        path: '/history',
        label: l10n.navHistory,
        icon: Icons.history_rounded,
        activeIcon: Icons.history_rounded,
      ),
      (
        path: '/voice',
        label: l10n.navVoice,
        icon: Icons.graphic_eq_rounded,
        activeIcon: Icons.graphic_eq_rounded,
      ),
      (
        path: '/memory',
        label: l10n.navMemory,
        icon: Icons.psychology_outlined,
        activeIcon: Icons.psychology_rounded,
      ),
      (
        path: '/settings',
        label: l10n.navSettings,
        icon: Icons.tune_rounded,
        activeIcon: Icons.tune_rounded,
      ),
      (
        path: '/profile',
        label: l10n.navProfile,
        icon: Icons.person_outline_rounded,
        activeIcon: Icons.person_rounded,
      ),
    ];

    final mobileItems = [
      navItems[0],
      navItems[1],
      navItems[3],
      navItems[4],
      navItems[5],
    ];

    if (!isWide && !isMedium) {
      final mobileIndex = mobileItems.indexWhere(
        (item) => currentPath.startsWith(item.path),
      );
      return Scaffold(
        appBar: AppBar(
          title: const AdbanLogo(size: 28),
          actions: [
            IconButton(
              tooltip: l10n.navHistory,
              onPressed: () => context.go('/history'),
              icon: const Icon(Icons.history_rounded),
            ),
            IconButton(
              tooltip: l10n.navProfile,
              onPressed: () => context.go('/profile'),
              icon: const Icon(Icons.person_outline_rounded),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: SafeArea(child: child),
        bottomNavigationBar: NavigationBar(
          selectedIndex: mobileIndex < 0 ? 0 : mobileIndex,
          onDestinationSelected: (idx) => context.go(mobileItems[idx].path),
          destinations: [
            for (final item in mobileItems)
              NavigationDestination(
                icon: Icon(item.icon),
                selectedIcon: Icon(item.activeIcon),
                label: item.label,
              ),
          ],
        ),
      );
    }

    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Row(
          children: [
            Container(
              width: isWide ? 248 : 80,
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                border: Border(
                  right: BorderSide(color: theme.colorScheme.outline, width: 1),
                ),
              ),
              child: Column(
                crossAxisAlignment: isWide
                    ? CrossAxisAlignment.stretch
                    : CrossAxisAlignment.center,
                children: [
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: isWide ? 18 : 12,
                      vertical: 18,
                    ),
                    child: AdbanLogo(
                      size: 32,
                      showText: isWide,
                      subtitle: isWide ? l10n.appTagline : null,
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: isWide ? 14 : 12),
                    child: FilledButton.icon(
                      onPressed: () => context.go('/chat'),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: isWide
                          ? Text(l10n.actionNewChat)
                          : const SizedBox.shrink(),
                      style: FilledButton.styleFrom(
                        minimumSize: Size(isWide ? double.infinity : 46, 44),
                        padding: isWide
                            ? const EdgeInsets.symmetric(horizontal: 14)
                            : EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      children: [
                        for (final item in navItems)
                          _SidebarItem(
                            label: item.label,
                            icon: item.icon,
                            activeIcon: item.activeIcon,
                            selected: currentPath.startsWith(item.path),
                            expanded: isWide,
                            onTap: () => context.go(item.path),
                          ),
                      ],
                    ),
                  ),
                  if (isWide)
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: AdbanCard(
                        padding: const EdgeInsets.all(12),
                        backgroundColor:
                            theme.colorScheme.surfaceContainerHighest,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                AdbanStatusPill(
                                  label: settings.language.code.toUpperCase(),
                                  icon: Icons.translate_rounded,
                                ),
                                const Spacer(),
                                IconButton(
                                  tooltip: l10n.themeTitle,
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () {
                                    final next =
                                        settings.themePreference ==
                                            AppThemePreference.dark
                                        ? AppThemePreference.light
                                        : AppThemePreference.dark;
                                    ref
                                        .read(appSettingsProvider.notifier)
                                        .setThemePreference(next);
                                  },
                                  icon: Icon(
                                    theme.brightness == Brightness.dark
                                        ? Icons.light_mode_outlined
                                        : Icons.dark_mode_outlined,
                                    size: 18,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              l10n.phaseBadge,
                              style: theme.textTheme.labelMedium,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              l10n.brandOrigin,
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontSize: 11,
                                color: AdbanColors.emerald,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.selected,
    required this.expanded,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
  final bool selected;
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final activeColor = theme.colorScheme.primary;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: selected
            ? activeColor.withValues(alpha: 0.12)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: expanded ? 12 : 0,
              vertical: 11,
            ),
            child: Row(
              mainAxisAlignment: expanded
                  ? MainAxisAlignment.start
                  : MainAxisAlignment.center,
              children: [
                Icon(
                  selected ? activeIcon : icon,
                  size: 20,
                  color: selected
                      ? activeColor
                      : theme.textTheme.bodyMedium?.color,
                ),
                if (expanded) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      label,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: selected
                            ? activeColor
                            : theme.textTheme.bodyLarge?.color,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
