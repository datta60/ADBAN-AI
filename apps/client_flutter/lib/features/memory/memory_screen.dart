import 'package:material_ui/material_ui.dart';

import '../../core/data/sample_data.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/theme/adban_theme.dart';
import '../../core/widgets/adban_card.dart';

class MemoryScreen extends StatefulWidget {
  const MemoryScreen({super.key});

  @override
  State<MemoryScreen> createState() => _MemoryScreenState();
}

class _MemoryScreenState extends State<MemoryScreen> {
  String _query = '';
  MemoryCategory? _categoryFilter;
  bool _showConsentDemo = true;
  late List<SampleMemoryItem> _memories;

  @override
  void initState() {
    super.initState();
    _memories = List.of(AdbanSampleData.initialMemories);
  }

  Future<void> _editMemory(SampleMemoryItem item) async {
    final controller = TextEditingController(text: item.content);
    final l10n = AppLocalizations.of(context);

    final updated = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.actionEdit),
        content: TextField(controller: controller, maxLines: 3),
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
    if (updated != null && updated.isNotEmpty) {
      setState(() {
        final idx = _memories.indexWhere((m) => m.id == item.id);
        if (idx >= 0) {
          _memories[idx] = item.copyWith(content: updated);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    final filtered = _memories.where((m) {
      if (_categoryFilter != null && m.category != _categoryFilter) {
        return false;
      }
      if (_query.isEmpty) return true;
      return m.content.toLowerCase().contains(_query.toLowerCase());
    }).toList();

    return Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.memoryTitle, style: theme.textTheme.headlineMedium),
                const SizedBox(height: 6),
                Text(l10n.memorySubtitle, style: theme.textTheme.bodyMedium),
                const SizedBox(height: 18),

                if (_showConsentDemo) ...[
                  AdbanCard(
                    borderColor: AdbanColors.amber.withValues(alpha: 0.6),
                    backgroundColor: AdbanColors.amber.withValues(alpha: 0.08),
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
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          l10n.memorySensitivePromptBody,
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
                              onPressed: () =>
                                  setState(() => _showConsentDemo = false),
                              child: Text(l10n.memoryConsentApprove),
                            ),
                            OutlinedButton(
                              onPressed: () =>
                                  setState(() => _showConsentDemo = false),
                              child: Text(l10n.memoryConsentDecline),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                ],

                TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search_rounded),
                    hintText: l10n.memorySearchHint,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: Text(l10n.historyAllFilter),
                      selected: _categoryFilter == null,
                      onSelected: (_) => setState(() => _categoryFilter = null),
                    ),
                    for (final cat in MemoryCategory.values)
                      ChoiceChip(
                        label: Text(
                          cat.name[0].toUpperCase() + cat.name.substring(1),
                        ),
                        selected: _categoryFilter == cat,
                        onSelected: (_) =>
                            setState(() => _categoryFilter = cat),
                      ),
                  ],
                ),
                const SizedBox(height: 18),

                for (final mem in filtered) ...[
                  AdbanCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            AdbanStatusPill(
                              label: mem.category.name.toUpperCase(),
                            ),
                            if (mem.isSensitive) ...[
                              const SizedBox(width: 8),
                              const AdbanStatusPill(
                                label: 'SENSITIVE · CONSENTED',
                                color: AdbanColors.amber,
                              ),
                            ],
                            const Spacer(),
                            IconButton(
                              tooltip: mem.isPinned
                                  ? l10n.actionUnpin
                                  : l10n.actionPin,
                              onPressed: () {
                                setState(() {
                                  final idx = _memories.indexOf(mem);
                                  _memories[idx] = mem.copyWith(
                                    isPinned: !mem.isPinned,
                                  );
                                });
                              },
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
                              onPressed: () => _editMemory(mem),
                              icon: const Icon(Icons.edit_outlined, size: 18),
                            ),
                            IconButton(
                              tooltip: l10n.actionDelete,
                              onPressed: () {
                                setState(() {
                                  _memories.removeWhere((m) => m.id == mem.id);
                                });
                              },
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
                        const SizedBox(height: 8),
                        Text(
                          'Source: ${mem.sourceTitle}',
                          style: theme.textTheme.labelMedium,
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
