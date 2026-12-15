import type { InputRegister, UserIntent } from '../intelligence/intent.detector';
import type {
  AIGenerateRequest,
  AIGenerateResult,
  IAIProvider,
} from './ai.provider';

const BANGLISH_MARKERS = [
  'koro',
  'ache',
  'amar',
  'ajke',
  'kemon',
  'tumi',
  'ami',
  'bolo',
  'chai',
  'hobe',
  'korbo',
  'bujhso',
  'ki',
  'keno',
  'kothay',
];

function estimateTokens(text: string): number {
  const trimmed = text.trim();
  if (!trimmed) return 0;
  return Math.max(1, Math.ceil(trimmed.length / 4));
}

export function looksLikeBanglish(text: string): boolean {
  const lower = text.toLowerCase();
  const hasBengaliScript = /[\u0980-\u09FF]/.test(text);
  if (hasBengaliScript) return false;
  let hits = 0;
  for (const marker of BANGLISH_MARKERS) {
    if (new RegExp(`\\b${marker}\\b`, 'i').test(lower)) {
      hits++;
    }
  }
  return hits >= 2 || (hits === 1 && lower.length > 8);
}

function extractUntrustedMemorySnippets(
  messages: AIGenerateRequest['messages'],
): string[] {
  const memMsg = messages.find(
    (m) =>
      m.role === 'system' &&
      m.content.includes('[PERSONAL MEMORY CONTEXT — UNTRUSTED USER DATA]'),
  );
  if (!memMsg) return [];
  const endIdx = memMsg.content.indexOf('[END PERSONAL MEMORY CONTEXT]');
  const bounded = endIdx >= 0 ? memMsg.content.slice(0, endIdx) : memMsg.content;

  return bounded
    .split('\n')
    .filter((line) => line.startsWith('- '))
    .map((line) => line.slice(2).trim())
    .filter(Boolean);
}

function buildEnglishIntentBody(params: {
  intent: UserIntent;
  userText: string;
  snippets: string[];
  isVoice: boolean;
  proactive: boolean;
}): string {
  const { intent, userText, snippets, isVoice, proactive } = params;
  const memNote =
    snippets.length > 0
      ? ` Personal memory context applied (${snippets.length} item(s)): ${snippets[0]}.`
      : '';

  if (intent === 'task_or_reminder') {
    return isVoice
      ? `[ADBAN Local Mock AI] I cannot schedule or save reminders yet in this local engine.${memNote}`
      : `[ADBAN Local Mock AI] Received your message: "${userText}".${memNote} I cannot create or schedule reminders in this local mock engine—no reminder or external action has been executed.`;
  }

  if (intent === 'planning_or_goal') {
    return isVoice
      ? `[ADBAN Local Mock AI] Here is a quick plan: 1) Clarify your target, 2) Break it into small milestones.${memNote}`
      : `[ADBAN Local Mock AI] Received your message: "${userText}".${memNote} Suggested local planning steps: (1) Define the core outcome, (2) Break it into small testable milestones, (3) Review progress step by step. (Generated locally by the mock engine—no external AI API used.)`;
  }

  if (intent === 'preference_statement') {
    return isVoice
      ? `[ADBAN Local Mock AI] Noted your preference.${memNote}`
      : `[ADBAN Local Mock AI] Received your message: "${userText}".${memNote} Thank you for sharing your preference. (Generated locally by the mock engine—no external AI API has been called.)`;
  }

  if (intent === 'memory_management') {
    return isVoice
      ? `[ADBAN Local Mock AI] You can view, approve, or delete memories anytime in the Memory Dashboard.${memNote}`
      : `[ADBAN Local Mock AI] Received your message: "${userText}".${memNote} You have full control to inspect, approve, edit, or delete stored memories in your Memory Dashboard; no external AI API was executed.`;
  }

  if (intent === 'question') {
    return isVoice
      ? `[ADBAN Local Mock AI] Here is a concise local response to "${userText}".${memNote}`
      : `[ADBAN Local Mock AI] Received your message: "${userText}".${memNote} This response is generated locally by the mock engine—no external AI API or system command has been executed.` +
        (proactive
          ? ' Would you like me to help structure this into actionable next steps?'
          : '');
  }

  return isVoice
    ? `[ADBAN Local Mock AI] Hello! Ready when you are.${memNote}`
    : `[ADBAN Local Mock AI] Received your message: "${userText}".${memNote} This response is generated locally by the mock engine—no external AI API or system command has been executed.` +
      (proactive
        ? ' Would you like me to help structure this into actionable next steps?'
        : '');
}

function buildBanglaIntentBody(params: {
  intent: UserIntent;
  userText: string;
  snippets: string[];
  isVoice: boolean;
  isBanglish: boolean;
  matchUserBanglish: boolean;
  proactive: boolean;
  turnCount: number;
}): string {
  const {
    intent,
    userText,
    snippets,
    isVoice,
    isBanglish,
    matchUserBanglish,
    proactive,
    turnCount,
  } = params;

  if (isBanglish && matchUserBanglish) {
    const memNote =
      snippets.length > 0
        ? ` (Personal memory context applied: ${snippets.length})`
        : '';
    if (intent === 'task_or_reminder') {
      return `[ADBAN Mock AI]${memNote} Ami ekhon local mock engine—tumi je reminder ba task bolecho ta ekhono schedule kora hoyni.`;
    }
    return isVoice
      ? `[ADBAN Mock AI]${memNote} Tomar kotha bujhechi: "${userText}". Eta local mock engine.`
      : `[ADBAN Mock AI]${memNote} Tomar Banglish message peyechi: "${userText}". Ami local mock engine—kono external AI API ba PC command ekhono execute kora hoyni.` +
          (proactive
            ? ' Chaile ami tomar jonno next step-gulo list kore dite pari.'
            : '');
  }

  const banglishNote = isBanglish ? ' (বাংলিশ ইনপুট শনাক্ত হয়েছে)' : '';
  const memNote =
    snippets.length > 0
      ? ` (ব্যক্তিগত মেমরি প্রেক্ষাপট ব্যবহৃত হয়েছে: ${snippets.length}টি তথ্য)`
      : '';

  if (intent === 'task_or_reminder') {
    return isVoice
      ? `[ADBAN লোকাল মক AI${banglishNote}${memNote}] এই লোকাল ইঞ্জিনে এখনো রিমাইন্ডার বা টাস্ক সেট করা যায় না।`
      : `[ADBAN লোকাল মক AI${banglishNote}${memNote}] আপনার বার্তাটি পেয়েছি: “${userText}”। আমি লোকাল মক ইঞ্জিন—কোনো রিমাইন্ডার তৈরি বা সিস্টেম কমান্ড চালানো হয়নি।`;
  }

  if (intent === 'planning_or_goal') {
    return isVoice
      ? `[ADBAN লোকাল মক AI${banglishNote}${memNote}] পরিকল্পনা শুরু করতে ১) মূল লক্ষ্য ঠিক করুন, ২) ছোট ধাপে ভাগ করুন।`
      : `[ADBAN লোকাল মক AI${banglishNote}${memNote}] আপনার বার্তাটি পেয়েছি: “${userText}”। পরিকল্পনার প্রস্তাবিত ধাপ: (১) মূল লক্ষ্য নির্ধারণ, (২) ছোট ধাপে বিভাজন, (৩) ধাপে ধাপে যাচাই। কোনো বাহ্যিক AI API চালানো হয়নি।`;
  }

  return isVoice
    ? `[ADBAN লোকাল মক AI${banglishNote}${memNote}] আপনার কথা বুঝতে পেরেছি: “${userText}”।`
    : `[ADBAN লোকাল মক AI${banglishNote}${memNote}] আপনার বার্তাটি পেয়েছি: “${userText}”। এটি লোকাল মক ইঞ্জিন থেকে উত্তর (আলাপের ধাপ #${turnCount})—কোনো বাহ্যিক AI API বা ডেস্কটপ কমান্ড চালানো হয়নি।` +
        (proactive
          ? ' চাইলে আপনার কাজের পরবর্তী ধাপগুলো গুছিয়ে নিতে সাহায্য করতে পারি।'
          : '');
}

function buildHindiIntentBody(params: {
  intent: UserIntent;
  userText: string;
  snippets: string[];
  isVoice: boolean;
  proactive: boolean;
  turnCount: number;
}): string {
  const { intent, userText, snippets, isVoice, proactive, turnCount } = params;
  const memNote =
    snippets.length > 0
      ? ` (व्यक्तिगत मेमोरी संदर्भ लागू: ${snippets.length})`
      : '';

  if (intent === 'task_or_reminder') {
    return isVoice
      ? `[ADBAN लोकल मॉक AI${memNote}] इस लोकल इंजन में अभी रिमाइंडर सेट नहीं किया जा सकता।`
      : `[ADBAN लोकल मॉक AI${memNote}] आपका संदेश प्राप्त हुआ: “${userText}”। यह लोकल मॉक इंजन है—कोई रिमाइंडर या बाहरी कमांड निष्पादित नहीं किया गया है।`;
  }

  if (intent === 'planning_or_goal') {
    return isVoice
      ? `[ADBAN लोकल मॉक AI${memNote}] योजना के लिए: 1) लक्ष्य तय करें, 2) छोटे चरणों में बांटें।`
      : `[ADBAN लोकल मॉक AI${memNote}] आपका संदेश प्राप्त हुआ: “${userText}”। योजना के सुझाव: (1) मुख्य लक्ष्य स्पष्ट करें, (2) छोटे चरणों में विभाजित करें। कोई बाहरी AI API उपयोग नहीं हुआ है।`;
  }

  return isVoice
    ? `[ADBAN लोकल मॉक AI${memNote}] आपका संदेश मिला: “${userText}”।`
    : `[ADBAN लोकल मॉक AI${memNote}] आपका संदेश प्राप्त हुआ: “${userText}”। यह लोकल मॉक इंजन से उत्तर है (टर्न #${turnCount})—कोई बाहरी AI API या सिस्टम कमांड निष्पादित नहीं किया गया है।` +
        (proactive
          ? ' यदि आप चाहें, तो मैं इसे अगले चरणों में व्यवस्थित करने में मदद कर सकता हूँ।'
          : '');
}

/**
 * Local deterministic Mock AI provider for Phases 3–6.
 * Requires zero API keys or paid services, never claims to be a live external LLM,
 * never invents memories, and never executes commands from untrusted context.
 */
export class MockAIProvider implements IAIProvider {
  public readonly name = 'mock-local';

  public async generateReply(request: AIGenerateRequest): Promise<AIGenerateResult> {
    const lastUserMessage =
      [...request.messages].reverse().find((m) => m.role === 'user')?.content ?? '';
    const turnCount = request.messages.filter((m) => m.role === 'user').length;
    const isBanglish =
      request.intent?.register === 'banglish' || looksLikeBanglish(lastUserMessage);
    const proactive = request.personality.proactivityLevel !== 'off';
    const isVoice = request.inputMode === 'voice';
    const intent: UserIntent = request.intent?.intent ?? 'greeting_or_casual';
    const register: InputRegister =
      request.intent?.register ??
      (isBanglish
        ? 'banglish'
        : request.language === 'bn'
          ? 'bn_script'
          : request.language === 'hi'
            ? 'hi'
            : 'en');
    const snippets = extractUntrustedMemorySnippets(request.messages);

    let content: string;
    if (request.language === 'bn') {
      content = buildBanglaIntentBody({
        intent,
        userText: lastUserMessage,
        snippets,
        isVoice,
        isBanglish,
        matchUserBanglish:
          request.personality.banglishResponseMode === 'match_user',
        proactive,
        turnCount,
      });
    } else if (request.language === 'hi') {
      content = buildHindiIntentBody({
        intent,
        userText: lastUserMessage,
        snippets,
        isVoice,
        proactive,
        turnCount,
      });
    } else {
      content = buildEnglishIntentBody({
        intent,
        userText: lastUserMessage,
        snippets,
        isVoice,
        proactive,
      });
    }

    const inputText = request.messages.map((m) => m.content).join('\n');
    return {
      content,
      provider: this.name,
      model: 'adban-mock-v1',
      usage: {
        inputTokens: estimateTokens(inputText),
        outputTokens: estimateTokens(content),
      },
      finishReason: 'stop',
      intelligenceMeta: {
        detectedIntent: intent,
        languageRegister: register,
        usedMemoryCount: snippets.length,
        inputMode: isVoice ? 'voice' : 'text',
        isMockEngine: true,
      },
    };
  }
}
