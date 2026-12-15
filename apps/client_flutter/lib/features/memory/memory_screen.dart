import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/network/memory_api_client.dart';
import '../../core/theme/adban_theme.dart';
import '../../core/widgets/adban_card.dart';
import 'memory_provider.dart';

class MemoryScreen extends ConsumerStatefulWidget {
  const MemoryScreen({super.key});

  @override
  ConsumerState<MemoryScreen> createState() => _MemoryScreenState();
}

class _MemoryScreenState extends ConsumerState<MemoryScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) {
        ref.read(memoryProvider.notifier).refresh();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _categoryLabel(AppLocalizations l10n, MemoryCategoryType cat) {
    switch (cat) {
      case MemoryCategoryType.profile:
        return l10n.memoryCatProfile;
      case MemoryCategoryType.preference:
        return l10n.memoryCatPreference;
      case MemoryCategoryType.routine:
        return l10n.memoryCatRoutine;
      case MemoryCategoryType.project:
        return l10n.memoryCatProject;
      case MemoryCategoryType.fact:
        return l10n.memoryCatFact;
    }
  }

  Future<void> _showCreateOrEditDialog({MemoryItem? existing}) async {
    final l10n = AppLocalizations.of(context);
    final controller = TextEditingController(text: existing?.content ?? '');
    var selectedCategory = existing?.category ?? MemoryCategoryType.fact;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(
            existing == null ? l10n.memoryCreateTitle : l10n.actionEdit,
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DropdownButtonFormField<MemoryCategoryType>(
                initialValue: selectedCategory,
                decoration: InputDecoration(
                  labelText: l10n.memoryCategoryLabel,
                ),
                items: [
                  for (final cat in MemoryCategoryType.values)
                    DropdownMenuItem(
                      value: cat,
                      child: Text(_categoryLabel(l10n, cat)),
                    ),
                ],
                onChanged: (v) {
                  if (v != null) {
                    setDialogState(() => selectedCategory = v);
                  }
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                maxLines: 3,
                maxLength: 500,
                decoration: InputDecoration(hintText: l10n.memoryContentHint),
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
      ),
    );

    final text = controller.text.trim();
    controller.dispose();
    if (saved != true || text.isEmpty) return;

    final notifier = ref.read(memoryProvider.notifier);
    if (existing == null) {
      await notifier.createMemory(category: selectedCategory, content: text);
    } else {
      await notifier.updateMemory(
        existing.id,
        content: text,
        category: selectedCategory,
      );
    }
  }

  Future<void> _confirmDeleteMemory(MemoryItem item) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.actionDelete),
        content: Text(l10n.memoryDeleteConfirm),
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
    if (confirmed == true) {
      await ref.read(memoryProvider.notifier).deleteMemory(item.id);
    }
  }

  Future<void> _confirmClearAll() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.memoryClearAllTitle),
        content: Text(l10n.memoryClearAllConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AdbanColors.crimson),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.memoryClearAllButton),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(memoryProvider.notifier).clearAllMemories();
    }
  }

  Future<void> _showSettingsDialog() async {
    final l10n = AppLocalizations.of(context);
    await showDialog<void>(
      context: context,
      builder: (ctx) => Consumer(
        builder: (ctx, ref, _) {
          final memState = ref.watch(memoryProvider);
          final settings = memState.settings;
          final notifier = ref.read(memoryProvider.notifier);

          return AlertDialog(
            title: Text(l10n.memorySettingsTitle),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.memorySettingEnabled),
                      subtitle: Text(l10n.memorySettingEnabledDesc),
                      value: settings.memoryEnabled,
                      onChanged: memState.isSubmitting
                          ? null
                          : (v) => notifier.updateSettings(memoryEnabled: v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.memorySettingAutoExtract),
                      subtitle: Text(l10n.memorySettingAutoExtractDesc),
                      value: settings.autoExtractEnabled,
                      onChanged:
                          memState.isSubmitting || !settings.memoryEnabled
                          ? null
                          : (v) =>
                                notifier.updateSettings(autoExtractEnabled: v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.memorySettingAskSensitive),
                      subtitle: Text(l10n.memorySettingAskSensitiveDesc),
                      value: settings.askBeforeSavingSensitive,
                      onChanged:
                          memState.isSubmitting || !settings.memoryEnabled
                          ? null
                          : (v) => notifier.updateSettings(
                              askBeforeSavingSensitive: v,
                            ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int?>(
                      initialValue: settings.retentionDays,
                      decoration: InputDecoration(
                        labelText: l10n.memorySettingRetention,
                      ),
                      items: [
                        DropdownMenuItem<int?>(
                          value: null,
                          child: Text(l10n.memoryRetentionForever),
                        ),
                        DropdownMenuItem<int?>(
                          value: 30,
                          child: Text(l10n.memoryRetention30),
                        ),
                        DropdownMenuItem<int?>(
                          value: 90,
                          child: Text(l10n.memoryRetention90),
                        ),
                        DropdownMenuItem<int?>(
                          value: 365,
                          child: Text(l10n.memoryRetention365),
                        ),
                      ],
                      onChanged: memState.isSubmitting
                          ? null
                          : (days) => notifier.updateSettings(
                              retentionDays: days,
                              clearRetentionDays: days == null,
                            ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(l10n.actionSave),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final memState = ref.watch(memoryProvider);
    final notifier = ref.read(memoryProvider.notifier);

    return Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.memoryTitle,
                            style: theme.textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            l10n.memorySubtitle,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.memorySettingsButton,
                      onPressed: _showSettingsDialog,
                      icon: const Icon(Icons.tune_rounded),
                    ),
                    IconButton(
                      tooltip: l10n.chatRetryButton,
                      onPressed: memState.isLoading ? null : notifier.refresh,
                      icon: const Icon(Icons.refresh_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    AdbanStatusPill(
                      label:
                          '${l10n.memoryActiveCountLabel}: ${memState.activeCount}',
                      color: AdbanColors.emerald,
                    ),
                    AdbanStatusPill(
                      label:
                          '${l10n.memoryPendingCountLabel}: ${memState.pendingCount}',
                      color: memState.pendingCount > 0
                          ? AdbanColors.amber
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                    FilledButton.icon(
                      onPressed: memState.isSubmitting
                          ? null
                          : () => _showCreateOrEditDialog(),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: Text(l10n.memoryAddButton),
                    ),
                    OutlinedButton.icon(
                      onPressed: _showSettingsDialog,
                      icon: const Icon(Icons.privacy_tip_outlined, size: 18),
                      label: Text(l10n.memorySettingsButton),
                    ),
                    if (memState.activeCount > 0 || memState.pendingCount > 0)
                      TextButton.icon(
                        onPressed: memState.isSubmitting
                            ? null
                            : _confirmClearAll,
                        icon: const Icon(
                          Icons.delete_sweep_outlined,
                          size: 18,
                          color: AdbanColors.crimson,
                        ),
                        label: Text(
                          l10n.memoryClearAllButton,
                          style: const TextStyle(color: AdbanColors.crimson),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),

                if (memState.isLoading)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: LinearProgressIndicator(),
                  ),

                if (memState.errorMessage != null) ...[
                  AdbanCard(
                    borderColor: AdbanColors.crimson.withValues(alpha: 0.6),
                    backgroundColor: AdbanColors.crimson.withValues(
                      alpha: 0.08,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.error_outline_rounded,
                          color: AdbanColors.crimson,
                        ),
                        const SizedBox(width: 10),
                        Expanded(child: Text(memState.errorMessage!)),
                        TextButton(
                          onPressed: notifier.refresh,
                          child: Text(l10n.chatRetryButton),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                if (memState.pendingMemories.isNotEmpty) ...[
                  Text(
                    l10n.memoryPendingSectionTitle,
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 10),
                  for (final pending in memState.pendingMemories) ...[
                    AdbanCard(
                      borderColor: AdbanColors.amber.withValues(alpha: 0.6),
                      backgroundColor: AdbanColors.amber.withValues(
                        alpha: 0.08,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.privacy_tip_outlined,
                                color: AdbanColors.amber,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  l10n.memorySensitivePromptTitle,
                                  style: theme.textTheme.titleSmall,
                                ),
                              ),
                              AdbanStatusPill(
                                label: _categoryLabel(
                                  l10n,
                                  pending.category,
                                ).toUpperCase(),
                                color: AdbanColors.amber,
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            pending.isSensitive
                                ? l10n.memoryPendingSensitiveHidden
                                : pending.content,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.textTheme.bodyLarge?.color,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            children: [
                              FilledButton(
                                onPressed: memState.isSubmitting
                                    ? null
                                    : () => notifier.approvePending(pending.id),
                                child: Text(l10n.memoryConsentApprove),
                              ),
                              OutlinedButton(
                                onPressed: memState.isSubmitting
                                    ? null
                                    : () => notifier.dismissPending(pending.id),
                                child: Text(l10n.memoryConsentDecline),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  const SizedBox(height: 8),
                ],

                TextField(
                  controller: _searchController,
                  onSubmitted: (v) => notifier.setFilters(searchQuery: v),
                  onChanged: (v) {
                    if (v.isEmpty && memState.searchQuery.isNotEmpty) {
                      notifier.setFilters(searchQuery: '');
                    }
                  },
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search_rounded),
                    hintText: l10n.memorySearchHint,
                    suffixIcon: IconButton(
                      onPressed: () => notifier.setFilters(
                        searchQuery: _searchController.text,
                      ),
                      icon: const Icon(Icons.arrow_forward_rounded),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: Text(l10n.historyAllFilter),
                      selected: memState.categoryFilter == null,
                      onSelected: (_) =>
                          notifier.setFilters(clearCategoryFilter: true),
                    ),
                    for (final cat in MemoryCategoryType.values)
                      ChoiceChip(
                        label: Text(_categoryLabel(l10n, cat)),
                        selected: memState.categoryFilter == cat,
                        onSelected: (_) =>
                            notifier.setFilters(categoryFilter: cat),
                      ),
                  ],
                ),
                const SizedBox(height: 18),

                if (!memState.isLoading && memState.activeMemories.isEmpty)
                  AdbanCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.memoryEmptyTitle,
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          l10n.memoryEmptySubtitle,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  )
                else ...[
                  for (final mem in memState.activeMemories) ...[
                    AdbanCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              AdbanStatusPill(
                                label: _categoryLabel(
                                  l10n,
                                  mem.category,
                                ).toUpperCase(),
                              ),
                              const SizedBox(width: 8),
                              AdbanStatusPill(
                                label: mem.sourceType.toUpperCase(),
                              ),
                              const Spacer(),
                              IconButton(
                                tooltip: mem.isPinned
                                    ? l10n.actionUnpin
                                    : l10n.actionPin,
                                onPressed: memState.isSubmitting
                                    ? null
                                    : () => notifier.togglePin(mem),
                                icon: Icon(
                                  mem.isPinned
                                      ? Icons.push_pin_rounded
                                      : Icons.push_pin_outlined,
                                  size: 18,
                                  color: mem.isPinned
                                      ? theme.colorScheme.primary
                                      : null,
                                ),
                              ),
                              IconButton(
                                tooltip: l10n.actionEdit,
                                onPressed: memState.isSubmitting
                                    ? null
                                    : () => _showCreateOrEditDialog(
                                        existing: mem,
                                      ),
                                icon: const Icon(Icons.edit_outlined, size: 18),
                              ),
                              IconButton(
                                tooltip: l10n.actionDelete,
                                onPressed: memState.isSubmitting
                                    ? null
                                    : () => _confirmDeleteMemory(mem),
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 18,
                                  color: AdbanColors.crimson,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(mem.content, style: theme.textTheme.bodyLarge),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (memState.nextCursor != null)
                    Center(
                      child: OutlinedButton(
                        onPressed: memState.isLoadingMore
                            ? null
                            : notifier.loadMore,
                        child: Text(l10n.memoryLoadMore),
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
