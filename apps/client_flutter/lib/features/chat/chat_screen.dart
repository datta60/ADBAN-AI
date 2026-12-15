import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/providers/app_settings_provider.dart';
import '../../core/theme/adban_theme.dart';
import '../../core/widgets/adban_card.dart';
import '../../core/widgets/intelligence_meta_badge.dart';
import '../auth/auth_provider.dart';
import 'chat_provider.dart';

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, this.initialPrompt, this.conversationId});

  final String? initialPrompt;
  final String? conversationId;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    if (widget.initialPrompt != null &&
        widget.initialPrompt!.trim().isNotEmpty) {
      _inputController.text = widget.initialPrompt!.trim();
    }
    if (widget.conversationId != null &&
        widget.conversationId!.trim().isNotEmpty) {
      Future.microtask(() {
        ref
            .read(activeChatProvider.notifier)
            .loadConversation(widget.conversationId!.trim());
      });
    }
  }

  @override
  void didUpdateWidget(covariant ChatScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.conversationId != oldWidget.conversationId &&
        widget.conversationId != null &&
        widget.conversationId!.trim().isNotEmpty) {
      Future.microtask(() {
        ref
            .read(activeChatProvider.notifier)
            .loadConversation(widget.conversationId!.trim());
      });
    }
  }

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _send([String? overrideText]) async {
    final text = (overrideText ?? _inputController.text).trim();
    if (text.isEmpty) return;

    if (overrideText == null) {
      _inputController.clear();
    }

    final ok = await ref.read(activeChatProvider.notifier).sendMessage(text);
    if (!ok && overrideText == null && mounted) {
      _inputController.text = text;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _renameConversation(String currentTitle) async {
    final l10n = AppLocalizations.of(context);
    final controller = TextEditingController(text: currentTitle);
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
      await ref.read(activeChatProvider.notifier).renameActive(nextTitle);
    }
  }

  Future<void> _deleteConversation() async {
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
      await ref.read(activeChatProvider.notifier).deleteActive();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final settings = ref.watch(appSettingsProvider);
    final auth = ref.watch(authProvider);
    final chat = ref.watch(activeChatProvider);
    final conv = chat.conversation;

    return Scaffold(
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              border: Border(
                bottom: BorderSide(color: theme.colorScheme.outline),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        conv?.title ?? l10n.navChat,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(
                        auth.status == AuthStatus.authenticated
                            ? '${l10n.appTagline} · Phase 3 Mock AI'
                            : l10n.chatHeaderSubtitle,
                        style: theme.textTheme.labelMedium,
                      ),
                    ],
                  ),
                ),
                AdbanStatusPill(
                  label: settings.language.nativeName,
                  icon: Icons.translate_rounded,
                ),
                const SizedBox(width: 6),
                IconButton(
                  tooltip: l10n.actionNewChat,
                  onPressed: () => ref
                      .read(activeChatProvider.notifier)
                      .startNewConversation(),
                  icon: const Icon(Icons.add_comment_outlined),
                ),
                if (conv != null) ...[
                  IconButton(
                    tooltip: l10n.chatRenameTitle,
                    onPressed: () => _renameConversation(conv.title),
                    icon: const Icon(Icons.edit_outlined),
                  ),
                  IconButton(
                    tooltip: l10n.chatDeleteTitle,
                    onPressed: _deleteConversation,
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: AdbanColors.crimson,
                    ),
                  ),
                ],
                IconButton(
                  tooltip: l10n.navVoice,
                  onPressed: () => context.go('/voice'),
                  icon: const Icon(Icons.graphic_eq_rounded),
                ),
              ],
            ),
          ),
          if (chat.errorMessage != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              color: AdbanColors.crimson.withValues(alpha: 0.12),
              child: Row(
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    size: 16,
                    color: AdbanColors.crimson,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      chat.errorMessage!,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: AdbanColors.crimson,
                      ),
                    ),
                  ),
                  if (chat.lastFailedContent != null)
                    TextButton(
                      onPressed: () => _send(chat.lastFailedContent),
                      child: Text(l10n.chatRetryButton),
                    ),
                ],
              ),
            ),
          Expanded(
            child: chat.isLoading
                ? const Center(child: CircularProgressIndicator())
                : chat.messages.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 44,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(height: 14),
                          Text(
                            l10n.chatEmptyTitle,
                            style: theme.textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            l10n.chatEmptySubtitle,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                  )
                : Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 880),
                      child: ListView.separated(
                        controller: _scrollController,
                        padding: const EdgeInsets.all(20),
                        itemCount: chat.messages.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 16),
                        itemBuilder: (context, index) {
                          final msg = chat.messages[index];
                          final isUser = msg.isUser;

                          return Align(
                            alignment: isUser
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 660),
                              child: AdbanCard(
                                backgroundColor: isUser
                                    ? theme.colorScheme.primary.withValues(
                                        alpha: 0.14,
                                      )
                                    : theme.colorScheme.surface,
                                borderColor: isUser
                                    ? theme.colorScheme.primary.withValues(
                                        alpha: 0.35,
                                      )
                                    : theme.colorScheme.outline,
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Text(
                                          isUser
                                              ? (auth.user?.displayName ??
                                                    'Arnob')
                                              : 'ADBAN AI',
                                          style: theme.textTheme.labelLarge
                                              ?.copyWith(
                                                color: isUser
                                                    ? theme.colorScheme.primary
                                                    : theme
                                                          .colorScheme
                                                          .secondary,
                                              ),
                                        ),
                                        const SizedBox(width: 8),
                                        AdbanStatusPill(
                                          label: msg.language.code
                                              .toUpperCase(),
                                        ),
                                        if (msg.inputMode == 'voice') ...[
                                          const SizedBox(width: 6),
                                          Icon(
                                            Icons.mic_none_rounded,
                                            size: 14,
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                        ],
                                        const Spacer(),
                                        Text(
                                          '#${msg.sequence}',
                                          style: theme.textTheme.labelMedium,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    SelectableText(
                                      msg.content,
                                      style: theme.textTheme.bodyLarge,
                                    ),
                                    if (!isUser &&
                                        chat.messageIntelligence[msg.id] !=
                                            null)
                                      IntelligenceMetaBadge(
                                        meta: chat.messageIntelligence[msg.id]!,
                                        hasHistoryContext: msg.sequence > 2,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
          ),
          if (chat.lastMemoryEvents != null && chat.lastMemoryEvents!.hasEvents)
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 880),
                child: MemoryEventBanner(
                  events: chat.lastMemoryEvents!,
                  onOpenMemory: () => context.go('/memory'),
                ),
              ),
            ),
          if (chat.isSending)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    l10n.chatSendingStatus,
                    style: theme.textTheme.labelMedium,
                  ),
                ],
              ),
            ),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              border: Border(top: BorderSide(color: theme.colorScheme.outline)),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 880),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'File Upload (Phase 7)',
                      onPressed: () {},
                      icon: const Icon(Icons.attach_file_rounded),
                    ),
                    IconButton(
                      tooltip: 'Camera Vision (Phase 7)',
                      onPressed: () {},
                      icon: const Icon(Icons.photo_camera_outlined),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: TextField(
                        controller: _inputController,
                        enabled: !chat.isSending,
                        onSubmitted: (_) => _send(),
                        decoration: InputDecoration(
                          hintText: l10n.chatInputHint,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      onPressed: chat.isSending ? null : () => _send(),
                      icon: const Icon(Icons.send_rounded, size: 17),
                      label: Text(l10n.actionSend),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
