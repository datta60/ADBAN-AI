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
  return memMsg.content
    .split('\n')
    .filter((line) => line.startsWith('- '))
    .map((line) => line.slice(2).trim())
    .filter(Boolean);
}

/**
 * Local Mock AI provider for Phase 3+.
 * Requires zero API keys or paid services and never claims to be a live external LLM
 * or to have executed external tools/commands.
 */
export class MockAIProvider implements IAIProvider {
  public readonly name = 'mock-local';

  public async generateReply(request: AIGenerateRequest): Promise<AIGenerateResult> {
    const lastUserMessage =
      [...request.messages].reverse().find((m) => m.role === 'user')?.content ?? '';
    const turnCount = request.messages.filter((m) => m.role === 'user').length;
    const isBanglish = looksLikeBanglish(lastUserMessage);
    const proactiveTip = request.personality.proactivityLevel !== 'off';
    const memorySnippets = extractUntrustedMemorySnippets(request.messages);

    let content: string;
    if (request.language === 'bn') {
      const memNote =
        memorySnippets.length > 0
          ? ` (ব্যক্তিগত মেমরি প্রেক্ষাপট ব্যবহৃত হয়েছে: ${memorySnippets.length}টি তথ্য)`
          : '';
      if (
        isBanglish &&
        request.personality.banglishResponseMode === 'match_user'
      ) {
        const banglishMemNote =
          memorySnippets.length > 0
            ? ` (Personal memory context applied: ${memorySnippets.length})`
            : '';
        content =
          `[ADBAN Mock AI${banglishMemNote}] Tomar Banglish message peyechi: "${lastUserMessage}". ` +
          `Ami local Phase 3 mock engine—kono external AI API ba PC command ekhono execute kora hoyni.` +
          (proactiveTip
            ? ' Chaile ami tomar jonno next step-gulo list kore dite pari.'
            : '');
      } else {
        const banglishNote = isBanglish ? ' (বাংলিশ ইনপুট শনাক্ত হয়েছে)' : '';
        content =
          `[ADBAN লোকাল মক AI${banglishNote}${memNote}] আপনার বার্তাটি পেয়েছি: “${lastUserMessage}”। ` +
          `এটি ফেজ ৩-এর লোকাল মক ইঞ্জিন থেকে উত্তর (আলাপের ধাপ #${turnCount})—কোনো বাহ্যিক AI API বা ডেস্কটপ কমান্ড চালানো হয়নি।` +
          (proactiveTip
            ? ' চাইলে আপনার কাজের পরবর্তী ধাপগুলো গুছিয়ে নিতে সাহায্য করতে পারি।'
            : '');
      }
    } else if (request.language === 'hi') {
      const memNote =
        memorySnippets.length > 0
          ? ` (व्यक्तिगत मेमोरी संदर्भ लागू: ${memorySnippets.length})`
          : '';
      content =
        `[ADBAN लोकल मॉक AI${memNote}] आपका संदेश प्राप्त हुआ: “${lastUserMessage}”। ` +
        `यह चरण 3 के लोकल मॉक इंजन से उत्तर है (टर्न #${turnCount})—कोई बाहरी AI API या सिस्टम कमांड निष्पादित नहीं किया गया है।` +
        (proactiveTip
          ? ' यदि आप चाहें, तो मैं इसे अगले चरणों में व्यवस्थित करने में मदद कर सकता हूँ।'
          : '');
    } else {
      const memNote =
        memorySnippets.length > 0
          ? ` Personal memory context applied (${memorySnippets.length} item(s)): ${memorySnippets[0]}.`
          : '';
      content =
        `[ADBAN Local Mock AI] Received your message: "${lastUserMessage}".${memNote} ` +
        `This response is generated locally by the Phase 3 mock engine (turn #${turnCount})—no external AI API or system command has been executed.` +
        (proactiveTip
          ? ' Would you like me to help structure this into actionable next steps?'
          : '');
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
    };
  }
}
