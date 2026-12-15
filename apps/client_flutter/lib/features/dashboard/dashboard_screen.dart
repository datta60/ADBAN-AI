import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/data/sample_data.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/providers/app_settings_provider.dart';
import '../../core/services/api_health_service.dart';
import '../../core/theme/adban_theme.dart';
import '../../core/widgets/adban_card.dart';

final backendHealthCheckerProvider = Provider<Future<bool> Function()>((ref) {
  return () async => (await ApiHealthService.checkConnection()) == true;
});

enum _BackendHealthState { checking, connected, disconnected }

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  final TextEditingController _quickPromptController = TextEditingController();
  _BackendHealthState _healthState = _BackendHealthState.checking;

  @override
  void initState() {
    super.initState();
    _checkBackendHealth();
  }

  @override
  void dispose() {
    _quickPromptController.dispose();
    super.dispose();
  }

  Future<void> _checkBackendHealth() async {
    if (mounted) {
      setState(() => _healthState = _BackendHealthState.checking);
    }
    bool isHealthy = false;
    try {
      final checker = ref.read(backendHealthCheckerProvider);
      isHealthy = await checker();
    } catch (_) {
      isHealthy = false;
    }
    if (!mounted) return;
    setState(() {
      _healthState = isHealthy
          ? _BackendHealthState.connected
          : _BackendHealthState.disconnected;
    });
  }

  void _openChatWithPrompt() {
    final prompt = _quickPromptController.text.trim();
    _quickPromptController.clear();
    if (prompt.isEmpty) {
      context.go('/chat');
    } else {
      context.go('/chat?prompt=${Uri.encodeComponent(prompt)}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final settings = ref.watch(appSettingsProvider);
    final pinnedMemories = AdbanSampleData.initialMemories
        .where((m) => m.isPinned)
        .toList();

    return Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    AdbanStatusPill(
                      label: l10n.phaseBadge,
                      icon: Icons.bolt_rounded,
                    ),
                    AdbanStatusPill(
                      label:
                          '${settings.language.nativeName} · ${settings.language.code.toUpperCase()}',
                      color: theme.colorScheme.secondary,
                      icon: Icons.translate_rounded,
                    ),
                    const AdbanStatusPill(
                      label: 'Desktop Agent: Safe Standby',
                      color: AdbanColors.emerald,
                      icon: Icons.shield_outlined,
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  l10n.dashboardGreeting,
                  style: theme.textTheme.displaySmall,
                ),
                const SizedBox(height: 6),
                Text(
                  l10n.dashboardSubtitle,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.textTheme.bodyMedium?.color,
                  ),
                ),
                const SizedBox(height: 22),

                // Quick Command Composer
                AdbanCard(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _quickPromptController,
                          onSubmitted: (_) => _openChatWithPrompt(),
                          decoration: InputDecoration(
                            hintText: l10n.dashboardPromptHint,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 8,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: l10n.navVoice,
                        onPressed: () => context.go('/voice'),
                        icon: const Icon(Icons.mic_none_rounded),
                      ),
                      const SizedBox(width: 6),
                      FilledButton.icon(
                        onPressed: _openChatWithPrompt,
                        icon: const Icon(Icons.arrow_upward_rounded, size: 18),
                        label: Text(l10n.navChat),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 28),
                Text(
                  l10n.dashboardCapabilitiesTitle,
                  style: theme.textTheme.headlineSmall,
                ),
                const SizedBox(height: 14),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final cols = constraints.maxWidth >= 900
                        ? 4
                        : constraints.maxWidth >= 560
                        ? 2
                        : 1;
                    final itemWidth =
                        (constraints.maxWidth - (14 * (cols - 1))) / cols;
                    final modules = [
                      (
                        title: l10n.navChat,
                        desc: 'Reasoning, code & Banglish-aware preview',
                        icon: Icons.chat_bubble_outline_rounded,
                        color: theme.colorScheme.primary,
                        route: '/chat',
                      ),
                      (
                        title: l10n.navVoice,
                        desc: '60fps Voice Orb · EN / বাংলা / हिन्दी',
                        icon: Icons.graphic_eq_rounded,
                        color: theme.colorScheme.secondary,
                        route: '/voice',
                      ),
                      (
                        title: l10n.navMemory,
                        desc:
                            '${AdbanSampleData.initialMemories.length} sample memories · Full control',
                        icon: Icons.psychology_outlined,
                        color: AdbanColors.emerald,
                        route: '/memory',
                      ),
                      (
                        title: l10n.settingsSafety,
                        desc: 'Allowlist only · Explicit approval',
                        icon: Icons.verified_user_outlined,
                        color: AdbanColors.amber,
                        route: '/settings',
                      ),
                    ];
                    return Wrap(
                      spacing: 14,
                      runSpacing: 14,
                      children: [
                        for (final m in modules)
                          SizedBox(
                            width: itemWidth,
                            child: AdbanCard(
                              onTap: () => context.go(m.route),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: m.color.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      m.icon,
                                      color: m.color,
                                      size: 22,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    m.title,
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    m.desc,
                                    style: theme.textTheme.bodyMedium,
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),

                const SizedBox(height: 28),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final twoCols = constraints.maxWidth >= 820;
                    final recentCard = AdbanCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  l10n.dashboardRecentChats,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleMedium,
                                ),
                              ),
                              const SizedBox(width: 8),
                              TextButton(
                                onPressed: () => context.go('/history'),
                                child: Text(l10n.historyAllFilter),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          for (final conv in AdbanSampleData.conversations.take(
                            3,
                          ))
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              onTap: () => context.go('/chat'),
                              leading: CircleAvatar(
                                backgroundColor: theme.colorScheme.primary
                                    .withValues(alpha: 0.12),
                                child: Text(
                                  conv.language.code.toUpperCase(),
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: theme.colorScheme.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              title: Text(
                                conv.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleSmall,
                              ),
                              subtitle: Text(
                                conv.preview,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: Text(
                                conv.timeLabel,
                                style: theme.textTheme.labelMedium,
                              ),
                            ),
                        ],
                      ),
                    );

                    final memoriesCard = AdbanCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  l10n.dashboardPinnedMemories,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleMedium,
                                ),
                              ),
                              const SizedBox(width: 8),
                              TextButton(
                                onPressed: () => context.go('/memory'),
                                child: Text(l10n.navMemory),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          for (final mem in pinnedMemories)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.push_pin_rounded,
                                    size: 16,
                                    color: theme.colorScheme.primary,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      mem.content,
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            color: theme
                                                .textTheme
                                                .bodyLarge
                                                ?.color,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          const Divider(height: 20),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  l10n.dashboardSystemStatus,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleSmall,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Refresh backend status',
                                visualDensity: VisualDensity.compact,
                                onPressed:
                                    _healthState == _BackendHealthState.checking
                                    ? null
                                    : _checkBackendHealth,
                                icon: const Icon(
                                  Icons.refresh_rounded,
                                  size: 18,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          _BackendStatusRow(state: _healthState),
                        ],
                      ),
                    );

                    if (!twoCols) {
                      return Column(
                        children: [
                          recentCard,
                          const SizedBox(height: 16),
                          memoriesCard,
                        ],
                      );
                    }

                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: recentCard),
                        const SizedBox(width: 16),
                        Expanded(child: memoriesCard),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BackendStatusRow extends StatelessWidget {
  const _BackendStatusRow({required this.state});

  final _BackendHealthState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final neutralColor =
        theme.textTheme.bodyMedium?.color ?? theme.colorScheme.onSurface;

    final (color, label) = switch (state) {
      _BackendHealthState.checking => (
        neutralColor,
        'Checking Backend Connection...',
      ),
      _BackendHealthState.connected => (
        AdbanColors.emerald,
        'Backend Connected · API Health OK',
      ),
      _BackendHealthState.disconnected => (
        AdbanColors.crimson,
        'Backend Disconnected · Check API Server',
      ),
    };

    return Row(
      children: [
        if (state == _BackendHealthState.checking)
          SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(strokeWidth: 2, color: color),
          )
        else
          Icon(
            state == _BackendHealthState.connected
                ? Icons.check_circle_outline_rounded
                : Icons.error_outline_rounded,
            size: 16,
            color: color,
          ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: AdbanTheme.monoStyle(color: color, fontSize: 12),
          ),
        ),
      ],
    );
  }
}
