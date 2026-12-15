import '../constants/app_constants.dart';

class SampleConversation {
  const SampleConversation({
    required this.id,
    required this.title,
    required this.preview,
    required this.language,
    required this.timeLabel,
    this.isPinned = false,
    this.messageCount = 6,
  });

  final String id;
  final String title;
  final String preview;
  final SupportedLanguage language;
  final String timeLabel;
  final bool isPinned;
  final int messageCount;
}

enum ChatSender { user, assistant }

class SampleActionProposal {
  const SampleActionProposal({
    required this.toolName,
    required this.target,
    required this.riskLabel,
    required this.approved,
  });

  final String toolName;
  final String target;
  final String riskLabel;
  final bool approved;
}

class SampleChatMessage {
  const SampleChatMessage({
    required this.id,
    required this.sender,
    required this.text,
    required this.timestamp,
    required this.language,
    this.codeSnippet,
    this.proposal,
  });

  final String id;
  final ChatSender sender;
  final String text;
  final String timestamp;
  final SupportedLanguage language;
  final String? codeSnippet;
  final SampleActionProposal? proposal;
}

enum MemoryCategory { profile, preference, routine, project }

class SampleMemoryItem {
  const SampleMemoryItem({
    required this.id,
    required this.category,
    required this.content,
    required this.sourceTitle,
    this.isPinned = false,
    this.isSensitive = false,
  });

  final String id;
  final MemoryCategory category;
  final String content;
  final String sourceTitle;
  final bool isPinned;
  final bool isSensitive;

  SampleMemoryItem copyWith({
    String? content,
    bool? isPinned,
  }) {
    return SampleMemoryItem(
      id: id,
      category: category,
      content: content ?? this.content,
      sourceTitle: sourceTitle,
      isPinned: isPinned ?? this.isPinned,
      isSensitive: isSensitive,
    );
  }
}

class SampleDevice {
  const SampleDevice({
    required this.name,
    required this.platform,
    required this.status,
    required this.lastActive,
  });

  final String name;
  final String platform;
  final String status;
  final String lastActive;
}

class AdbanSampleData {
  static const List<SampleConversation> conversations = [
    SampleConversation(
      id: 'conv-1',
      title: 'ADBAN AI Phase 1 Architecture',
      preview:
          'Verified Express + TypeScript health routes and Flutter responsive shell.',
      language: SupportedLanguage.en,
      timeLabel: '10m ago',
      isPinned: true,
      messageCount: 14,
    ),
    SampleConversation(
      id: 'conv-2',
      title: 'ঢাকা প্রজেক্ট শিডিউল ও রিমাইন্ডার',
      preview:
          'আজ বিকাল ৪টায় টিম সিঙ্ক—আমি কি একটি রিমাইন্ডার সেট করে দেব?',
      language: SupportedLanguage.bn,
      timeLabel: '1h ago',
      isPinned: true,
      messageCount: 8,
    ),
    SampleConversation(
      id: 'conv-3',
      title: 'Desktop File Organizer Safety Plan',
      preview:
          'Proposed allowlisted PDF move in ~/Downloads (awaiting approval).',
      language: SupportedLanguage.en,
      timeLabel: 'Yesterday',
      messageCount: 11,
    ),
    SampleConversation(
      id: 'conv-4',
      title: 'दैनिक कार्य सारांश और नोट्स',
      preview: 'आज के तीन मुख्य कार्य प्राथमिकता के अनुसार क्रमबद्ध किए गए हैं।',
      language: SupportedLanguage.hi,
      timeLabel: '2d ago',
      messageCount: 5,
    ),
  ];

  static const List<SampleChatMessage> initialChatMessages = [
    SampleChatMessage(
      id: 'm1',
      sender: ChatSender.user,
      text:
          'Ajke amar architecture review meeting ache 4 tay. Reminder draft koro and verify our API health contract.',
      timestamp: '09:30',
      language: SupportedLanguage.bn,
    ),
    SampleChatMessage(
      id: 'm2',
      sender: ChatSender.assistant,
      text:
          'অবশ্যই, অর্ণব। আমি আপনার বাংলিশ বার্তাটি বুঝেছি এবং বিকাল ৪:০০ টায় আর্কিটেকচার রিভিউ মিটিংয়ের জন্য একটি রিমাইন্ডার প্রস্তাব তৈরি করেছি।\n\nনোট: ফেজ ১ UI প্রিভিউ মোডে কোনো লাইভ ক্যালেন্ডার বা ডেস্কটপ অ্যাকশন এখনো কার্যকর করা হয়নি—নিচে প্রস্তাবিত অ্যাকশনটি দেখুন:',
      timestamp: '09:30',
      language: SupportedLanguage.bn,
      proposal: SampleActionProposal(
        toolName: 'productivity.create_reminder',
        target: 'Architecture Review · Today 16:00 (Asia/Dhaka)',
        riskLabel: 'Low · Reversible',
        approved: false,
      ),
    ),
    SampleChatMessage(
      id: 'm3',
      sender: ChatSender.user,
      text: 'Show the strict API health response shape as well.',
      timestamp: '09:32',
      language: SupportedLanguage.en,
    ),
    SampleChatMessage(
      id: 'm4',
      sender: ChatSender.assistant,
      text:
          'Here is the Phase 1 `/api/v1/health` JSON contract enforced by Zod on the Express gateway:',
      timestamp: '09:32',
      language: SupportedLanguage.en,
      codeSnippet: '''{
  "success": true,
  "data": {
    "status": "ok",
    "service": "ADBAN AI",
    "supportedLanguages": ["en", "bn", "hi"]
  }
}''',
    ),
  ];

  static const List<SampleMemoryItem> initialMemories = [
    SampleMemoryItem(
      id: 'mem-1',
      category: MemoryCategory.profile,
      content: 'Creator & primary user: Arnob Datta, based in Bangladesh (UTC+6).',
      sourceTitle: 'Onboarding Profile',
      isPinned: true,
    ),
    SampleMemoryItem(
      id: 'mem-2',
      category: MemoryCategory.preference,
      content:
          'Prefers natural Bangladeshi Bangla responses even when typing in Banglish.',
      sourceTitle: 'Language Calibration',
      isPinned: true,
    ),
    SampleMemoryItem(
      id: 'mem-3',
      category: MemoryCategory.project,
      content:
          'Building ADBAN AI across Windows, macOS, Android, iOS, and Web using Flutter + Express TS.',
      sourceTitle: 'ADBAN AI Phase 1 Architecture',
      isPinned: true,
    ),
    SampleMemoryItem(
      id: 'mem-4',
      category: MemoryCategory.routine,
      content: 'Prefers concise morning executive briefings around 09:00 BST.',
      sourceTitle: 'Daily Schedule Chat',
    ),
    SampleMemoryItem(
      id: 'mem-5',
      category: MemoryCategory.preference,
      content:
          'Allergy / medical reminder preference (Sample sensitive item awaiting policy review).',
      sourceTitle: 'Sensitive Consent Demo',
      isSensitive: true,
    ),
  ];

  static const List<SampleDevice> devices = [
    SampleDevice(
      name: 'MacBook Pro (Apple Silicon)',
      platform: 'macOS',
      status: 'Active Preview Host',
      lastActive: 'Now',
    ),
    SampleDevice(
      name: 'Chrome Web Workspace',
      platform: 'Web',
      status: 'Verified Target',
      lastActive: 'Now',
    ),
    SampleDevice(
      name: 'Windows Workstation',
      platform: 'Windows 11',
      status: 'Planned (Win Runner)',
      lastActive: 'Phase 2 Auth Target',
    ),
    SampleDevice(
      name: 'Android & iOS Clients',
      platform: 'Mobile',
      status: 'Pending Native SDKs',
      lastActive: 'Scaffold Ready',
    ),
  ];
}
