import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/network/chat_api_client.dart';
import '../../core/theme/adban_theme.dart';
import '../../core/widgets/adban_card.dart';
import '../chat/chat_provider.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  String _query = '';
  bool _pinnedOnly = false;

  Future<void> _rename(ChatConversation conv) async {
    final l10n = AppLocalizations.of(context);
    final controller = TextEditingController(text: conv.title);
    final nextTitle = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.chatRenameTitle),
        content: TextField(controller: controller),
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
    if (nextTitle != null && nextTitle.isNotEmpty) {
      await ref.read(conversationsProvider.notifier).rename(conv.id, nextTitle);
    }
  }

  Future<void> _delete(ChatConversation conv) async {
    final l10n = AppLocalizations.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.chatDeleteTitle),
        content: Text(l10n.chatDeleteConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AdbanColors.crimson),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.actionDelete),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await ref.read(conversationsProvider.notifier).delete(conv.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final convState = ref.watch(conversationsProvider);

    final filtered = convState.items.where((c) {
      if (_pinnedOnly && !c.isPinned) return false;
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return c.title.toLowerCase().contains(q) ||
          c.lastMessagePreview.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 920),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.historyTitle,
                        style: theme.textTheme.headlineMedium,
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.chatRetryButton,
                      onPressed: () =>
                          ref.read(conversationsProvider.notifier).load(),
                      icon: const Icon(Icons.refresh_rounded),
                    ),
                    const SizedBox(width: 6),
                    FilledButton.icon(
                      onPressed: () {
                        ref
                            .read(activeChatProvider.notifier)
                            .startNewConversation();
                        context.go('/chat');
                      },
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: Text(l10n.actionNewChat),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        onChanged: (v) => setState(() => _query = v),
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.search_rounded),
                          hintText: l10n.historySearchHint,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    FilterChip(
                      label: Text(l10n.historyAllFilter),
                      selected: !_pinnedOnly,
                      onSelected: (_) => setState(() => _pinnedOnly = false),
                    ),
                    const SizedBox(width: 8),
                    FilterChip(
                      label: Text(l10n.historyPinnedFilter),
                      selected: _pinnedOnly,
                      onSelected: (_) => setState(() => _pinnedOnly = true),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                if (convState.isLoading)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (filtered.isEmpty)
                  AdbanCard(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text(
                          l10n.chatHistoryEmpty,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    ),
                  )
                else
                  for (final conv in filtered) ...[
                    AdbanCard(
                      onTap: () =>
                          context.go('/chat?conversationId=${conv.id}'),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            backgroundColor: theme.colorScheme.primary
                                .withValues(alpha: 0.14),
                            child: Text(
                              conv.language.code.toUpperCase(),
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: theme.colorScheme.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        conv.title,
                                        style: theme.textTheme.titleMedium,
                                      ),
                                    ),
                                    Text(
                                      '${conv.messageCount} msgs',
                                      style: theme.textTheme.labelMedium,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  conv.lastMessagePreview,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodyMedium,
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    AdbanStatusPill(
                                      label: conv.language.nativeName,
                                    ),
                                    const Spacer(),
                                    IconButton(
                                      tooltip: conv.isPinned
                                          ? l10n.actionUnpin
                                          : l10n.actionPin,
                                      onPressed: () => ref
                                          .read(conversationsProvider.notifier)
                                          .togglePin(conv),
                                      icon: Icon(
                                        conv.isPinned
                                            ? Icons.push_pin_rounded
                                            : Icons.push_pin_outlined,
                                        size: 18,
                                        color: conv.isPinned
                                            ? theme.colorScheme.primary
                                            : null,
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: l10n.actionEdit,
                                      onPressed: () => _rename(conv),
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 18,
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: l10n.actionDelete,
                                      onPressed: () => _delete(conv),
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        size: 18,
                                        color: AdbanColors.crimson,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
