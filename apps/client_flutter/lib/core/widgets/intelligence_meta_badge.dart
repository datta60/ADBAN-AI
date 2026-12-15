import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../network/chat_api_client.dart';
import '../theme/adban_theme.dart';
import 'adban_card.dart';

String localizedIntentLabel(AppLocalizations l10n, String intent) {
  switch (intent) {
    case 'question':
      return l10n.intelIntentQuestion;
    case 'preference_statement':
      return l10n.intelIntentPreference;
    case 'planning_or_goal':
      return l10n.intelIntentPlanning;
    case 'task_or_reminder':
      return l10n.intelIntentTask;
    case 'memory_management':
      return l10n.intelIntentMemory;
    case 'greeting_or_casual':
    default:
      return l10n.intelIntentCasual;
  }
}

String localizedRegisterLabel(AppLocalizations l10n, String register) {
  switch (register) {
    case 'bn_script':
      return l10n.intelRegisterBn;
    case 'banglish':
      return l10n.intelRegisterBanglish;
    case 'hi':
      return l10n.intelRegisterHi;
    case 'en':
    default:
      return l10n.intelRegisterEn;
  }
}

/// Compact, expandable intelligence transparency footer for assistant replies.
/// Never exposes raw memory text and clearly identifies local mock execution.
class IntelligenceMetaBadge extends StatefulWidget {
  const IntelligenceMetaBadge({
    super.key,
    required this.meta,
    this.hasHistoryContext = false,
  });

  final ChatIntelligenceMeta meta;
  final bool hasHistoryContext;

  @override
  State<IntelligenceMetaBadge> createState() => _IntelligenceMetaBadgeState();
}

class _IntelligenceMetaBadgeState extends State<IntelligenceMetaBadge> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final meta = widget.meta;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => setState(() => _expanded = !_expanded),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Icon(
                  _expanded
                      ? Icons.expand_less_rounded
                      : Icons.psychology_alt_outlined,
                  size: 16,
                  color: theme.colorScheme.secondary,
                ),
                Text(
                  l10n.intelDetailsToggle,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.secondary,
                  ),
                ),
                AdbanStatusPill(
                  label: localizedIntentLabel(l10n, meta.detectedIntent),
                ),
                if (meta.usedMemoryCount > 0)
                  AdbanStatusPill(
                    label: '${l10n.intelMemoryUsed} (${meta.usedMemoryCount})',
                    color: AdbanColors.emerald,
                  ),
              ],
            ),
          ),
        ),
        if (_expanded) ...[
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest.withValues(
                alpha: 0.65,
              ),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Wrap(
              spacing: 12,
              runSpacing: 6,
              children: [
                Text(
                  '${l10n.intelIntentLabel}: ${localizedIntentLabel(l10n, meta.detectedIntent)}',
                  style: theme.textTheme.labelMedium,
                ),
                Text(
                  '${l10n.intelRegisterLabel}: ${localizedRegisterLabel(l10n, meta.languageRegister)}',
                  style: theme.textTheme.labelMedium,
                ),
                Text(
                  meta.usedMemoryCount > 0
                      ? '${l10n.intelMemoryUsed} (${meta.usedMemoryCount})'
                      : l10n.intelNoMemoryUsed,
                  style: theme.textTheme.labelMedium,
                ),
                if (widget.hasHistoryContext)
                  Text(
                    l10n.intelHistoryUsed,
                    style: theme.textTheme.labelMedium,
                  ),
                if (meta.isMockEngine)
                  Text(
                    l10n.intelLocalMockBadge,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: AdbanColors.amber,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Non-intrusive banner for backend-reported memory events without exposing
/// sensitive or pending memory contents.
class MemoryEventBanner extends StatelessWidget {
  const MemoryEventBanner({
    super.key,
    required this.events,
    required this.onOpenMemory,
  });

  final ChatMemoryEvents events;
  final VoidCallback onOpenMemory;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final hasPending = events.pendingConsentCount > 0;
    final color = hasPending ? AdbanColors.amber : AdbanColors.emerald;
    final message = hasPending
        ? l10n.intelMemoryPendingNotice
        : l10n.intelMemorySavedNotice;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      child: AdbanCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        borderColor: color.withValues(alpha: 0.55),
        backgroundColor: color.withValues(alpha: 0.08),
        child: Row(
          children: [
            Icon(
              hasPending
                  ? Icons.privacy_tip_outlined
                  : Icons.auto_awesome_outlined,
              size: 18,
              color: color,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            TextButton(
              onPressed: onOpenMemory,
              child: Text(l10n.intelOpenMemoryButton),
            ),
          ],
        ),
      ),
    );
  }
}
