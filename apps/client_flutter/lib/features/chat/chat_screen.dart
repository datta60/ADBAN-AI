import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/data/sample_data.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/providers/app_settings_provider.dart';
import '../../core/theme/adban_theme.dart';
import '../../core/widgets/adban_card.dart';

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, this.initialPrompt});

  final String? initialPrompt;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  late List<SampleChatMessage> _messages;
  bool _proposalApproved = false;

  @override
  void initState() {
    super.initState();
    _messages = List.of(AdbanSampleData.initialChatMessages);
    if (widget.initialPrompt != null &&
        widget.initialPrompt!.trim().isNotEmpty) {
      _inputController.text = widget.initialPrompt!.trim();
    }
  }

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _sendSampleMessage() {
    final text = _inputController.text.trim();
    if (text.isEmpty) return;

    final activeLang = ref.read(appSettingsProvider).language;
    final userMsg = SampleChatMessage(
      id: 'u-${DateTime.now().millisecondsSinceEpoch}',
      sender: ChatSender.user,
      text: text,
      timestamp: 'Now',
      language: activeLang,
    );

    final replyText = switch (activeLang) {
      SupportedLanguage.bn => 'আপনার বার্তা পেয়েছি। এটি ফেজ ১ UI প্রিভিউ—লাইভ OpenAI API ও পার্সোনাল মেমোরি ধাপ ৩ ও ৫-এ যুক্ত হবে। আমি কখনো না-করা কাজকে সম্পন্ন বলে দাবি করি না।',
      SupportedLanguage.hi => 'आपका संदेश प्राप्त हुआ। यह चरण 1 UI प्रीव्यू है—लाइव OpenAI API और मेमोरी चरण 3 व 5 में जुड़ेंगे। मैं बिना निष्पादित कार्य को पूर्ण नहीं बताऊँगा।',
      SupportedLanguage.en => 'Message received in Phase 1 UI preview mode. Live OpenAI reasoning and tool execution connect in Phase 3+. I will never claim an unexecuted action has completed.',
    };

    final assistantMsg = SampleChatMessage(
      id: 'a-${DateTime.now().millisecondsSinceEpoch}',
      sender: ChatSender.assistant,
      text: replyText,
      timestamp: 'Now',
      language: activeLang,
    );

    setState(() {
      _messages.add(userMsg);
      _messages.add(assistantMsg);
      _inputController.clear();
    });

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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final settings = ref.watch(appSettingsProvider);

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
                      Text(l10n.navChat, style: theme.textTheme.titleMedium),
                      Text(
                        l10n.chatHeaderSubtitle,
                        style: theme.textTheme.labelMedium,
                      ),
                    ],
                  ),
                ),
                AdbanStatusPill(
                  label: settings.language.nativeName,
                  icon: Icons.translate_rounded,
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: l10n.navVoice,
                  onPressed: () => context.go('/voice'),
                  icon: const Icon(Icons.graphic_eq_rounded),
                ),
              ],
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 9),
            color: theme.colorScheme.primary.withValues(alpha: 0.08),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 16,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.chatPreviewBanner,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.textTheme.bodyLarge?.color,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 880),
                child: ListView.separated(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(20),
                  itemCount: _messages.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 16),
                  itemBuilder: (context, index) {
                    final msg = _messages[index];
                    final isUser = msg.sender == ChatSender.user;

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
                                    isUser ? 'Arnob' : 'ADBAN AI',
                                    style: theme.textTheme.labelLarge?.copyWith(
                                      color: isUser
                                          ? theme.colorScheme.primary
                                          : theme.colorScheme.secondary,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  AdbanStatusPill(
                                    label: msg.language.code.toUpperCase(),
                                  ),
                                  const Spacer(),
                                  Text(
                                    msg.timestamp,
                                    style: theme.textTheme.labelMedium,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              SelectableText(
                                msg.text,
                                style: theme.textTheme.bodyLarge,
                              ),
                              if (msg.codeSnippet != null) ...[
                                const SizedBox(height: 12),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: theme
                                        .colorScheme
                                        .surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: theme.colorScheme.outline,
                                    ),
                                  ),
                                  child: SelectableText(
                                    msg.codeSnippet!,
                                    style: AdbanTheme.monoStyle(
                                      color: theme.textTheme.bodyLarge!.color!,
                                    ),
                                  ),
                                ),
                              ],
                              if (msg.proposal != null) ...[
                                const SizedBox(height: 12),
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: theme
                                        .colorScheme
                                        .surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: _proposalApproved
                                          ? AdbanColors.emerald
                                          : AdbanColors.amber,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Icon(
                                            _proposalApproved
                                                ? Icons.check_circle_outline
                                                : Icons.security_rounded,
                                            size: 16,
                                            color: _proposalApproved
                                                ? AdbanColors.emerald
                                                : AdbanColors.amber,
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              l10n.chatProposalTitle,
                                              style: theme.textTheme.titleSmall,
                                            ),
                                          ),
                                          AdbanStatusPill(
                                            label: _proposalApproved
                                                ? l10n.chatProposalApproved
                                                : l10n.chatProposalPending,
                                            color: _proposalApproved
                                                ? AdbanColors.emerald
                                                : AdbanColors.amber,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        '${msg.proposal!.toolName} → ${msg.proposal!.target}',
                                        style: AdbanTheme.monoStyle(
                                          color: theme
                                              .textTheme
                                              .bodyMedium!
                                              .color!,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      Row(
                                        children: [
                                          Text(
                                            msg.proposal!.riskLabel,
                                            style: theme.textTheme.labelMedium,
                                          ),
                                          const Spacer(),
                                          if (!_proposalApproved)
                                            FilledButton(
                                              onPressed: () => setState(
                                                () => _proposalApproved = true,
                                              ),
                                              child: const Text(
                                                'Simulate Approve',
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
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
                        onSubmitted: (_) => _sendSampleMessage(),
                        decoration: InputDecoration(
                          hintText: l10n.chatInputHint,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      onPressed: _sendSampleMessage,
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
