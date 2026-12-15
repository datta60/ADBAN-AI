import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/data/sample_data.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/widgets/adban_card.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  String _query = '';
  bool _pinnedOnly = false;
  late List<SampleConversation> _items;

  @override
  void initState() {
    super.initState();
    _items = List.of(AdbanSampleData.conversations);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    final filtered = _items.where((c) {
      if (_pinnedOnly && !c.isPinned) return false;
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return c.title.toLowerCase().contains(q) ||
          c.preview.toLowerCase().contains(q);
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
                    FilledButton.icon(
                      onPressed: () => context.go('/chat'),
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
                for (final conv in filtered) ...[
                  AdbanCard(
                    onTap: () => context.go('/chat'),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          backgroundColor: theme.colorScheme.primary.withValues(
                            alpha: 0.14,
                          ),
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
                                    conv.timeLabel,
                                    style: theme.textTheme.labelMedium,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                conv.preview,
                                style: theme.textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  AdbanStatusPill(
                                    label: conv.language.nativeName,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '${conv.messageCount} msgs',
                                    style: theme.textTheme.labelMedium,
                                  ),
                                  const Spacer(),
                                  IconButton(
                                    tooltip: conv.isPinned
                                        ? l10n.actionUnpin
                                        : l10n.actionPin,
                                    onPressed: () {
                                      setState(() {
                                        final idx = _items.indexOf(conv);
                                        _items[idx] = SampleConversation(
                                          id: conv.id,
                                          title: conv.title,
                                          preview: conv.preview,
                                          language: conv.language,
                                          timeLabel: conv.timeLabel,
                                          isPinned: !conv.isPinned,
                                          messageCount: conv.messageCount,
                                        );
                                      });
                                    },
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
