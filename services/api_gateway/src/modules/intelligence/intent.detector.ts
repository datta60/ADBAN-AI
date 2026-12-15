import type { SupportedLanguage } from '../../core/constants';

export type UserIntent =
  | 'question'
  | 'preference_statement'
  | 'planning_or_goal'
  | 'task_or_reminder'
  | 'memory_management'
  | 'greeting_or_casual';

export type InputRegister = 'en' | 'bn_script' | 'banglish' | 'hi';

export interface IntentAnalysis {
  intent: UserIntent;
  confidence: number;
  register: InputRegister;
  isMixedLanguage: boolean;
  signals: string[];
}

export interface IIntentDetector {
  readonly name: string;
  detect(input: {
    text: string;
    preferredLanguage?: SupportedLanguage;
  }): IntentAnalysis;
}

const BANGLISH_MARKERS = new Set([
  'ami',
  'amar',
  'tumi',
  'tomar',
  'apni',
  'apnar',
  'ajke',
  'kal',
  'kemon',
  'acho',
  'achen',
  'ache',
  'ki',
  'keno',
  'kothay',
  'kivabe',
  'kokhon',
  'koro',
  'korbo',
  'korchi',
  'kori',
  'chai',
  'hobe',
  'bujhso',
  'valo',
  'valobashi',
  'pochondo',
  'mone',
  'rekho',
  'rakhbe',
  'bhule',
  'jao',
  'basha',
  'thaki',
  'naam',
  'kaj',
  'ekhon',
  'sob',
  'dhonnobad',
  'bolo',
  'bolun',
  'dao',
  'niye',
  'jonno',
]);

function countMatches(text: string, regex: RegExp): number {
  return text.match(regex)?.length ?? 0;
}

export function detectInputRegister(
  text: string,
  preferredLanguage?: SupportedLanguage,
): { register: InputRegister; isMixedLanguage: boolean; signals: string[] } {
  const trimmed = text.trim();
  if (!trimmed) {
    const fallback: InputRegister =
      preferredLanguage === 'bn'
        ? 'bn_script'
        : preferredLanguage === 'hi'
          ? 'hi'
          : 'en';
    return { register: fallback, isMixedLanguage: false, signals: ['register:empty_fallback'] };
  }

  const bnChars = countMatches(trimmed, /[\u0980-\u09FF]/g);
  const hiChars = countMatches(trimmed, /[\u0900-\u097F]/g);
  const latinWords = trimmed.toLowerCase().match(/\b[a-z]{2,}\b/g) ?? [];

  let banglishHits = 0;
  for (const w of latinWords) {
    if (BANGLISH_MARKERS.has(w)) {
      banglishHits += 1;
    }
  }

  if (bnChars >= 2 && bnChars >= hiChars) {
    const isMixed = latinWords.length >= 2;
    return {
      register: 'bn_script',
      isMixedLanguage: isMixed,
      signals: [isMixed ? 'register:bn_script_mixed' : 'register:bn_script'],
    };
  }

  if (hiChars >= 2) {
    const isMixed = latinWords.length >= 2;
    return {
      register: 'hi',
      isMixedLanguage: isMixed,
      signals: [isMixed ? 'register:hi_mixed' : 'register:hi'],
    };
  }

  const isBanglish =
    banglishHits >= 2 ||
    (banglishHits === 1 &&
      (preferredLanguage === 'bn' || latinWords.length <= 5));

  if (isBanglish) {
    const nonMarkerLatin = latinWords.length - banglishHits;
    const isMixed = nonMarkerLatin >= 2;
    return {
      register: 'banglish',
      isMixedLanguage: isMixed,
      signals: [isMixed ? 'register:banglish_mixed' : 'register:banglish'],
    };
  }

  if (latinWords.length > 0) {
    return {
      register: 'en',
      isMixedLanguage: bnChars > 0 || hiChars > 0,
      signals: ['register:en'],
    };
  }

  const fallback: InputRegister =
    preferredLanguage === 'bn'
      ? 'bn_script'
      : preferredLanguage === 'hi'
        ? 'hi'
        : 'en';
  return { register: fallback, isMixedLanguage: false, signals: ['register:fallback'] };
}

interface IntentRule {
  intent: UserIntent;
  weight: number;
  patterns: RegExp[];
}

const INTENT_RULES: IntentRule[] = [
  {
    intent: 'memory_management',
    weight: 0.94,
    patterns: [
      /\b(?:what do you remember|show my memor(?:y|ies)|forget (?:that|my|this)|delete (?:that|my) memory|remember (?:that|this))\b/i,
      /(?:মনে রেখো|মনে রাখবে|ভুলে যাও|আমার মেমরি|কি মনে আছে|কী মনে আছে)/u,
      /\b(?:mone rekho|mone rakhbe|bhule jao|amar memory|ki mone ache)\b/i,
      /(?:याद रखो|याद रखना|भूल जाओ|मेरी मेमोरी|क्या याद है)/u,
    ],
  },
  {
    intent: 'task_or_reminder',
    weight: 0.92,
    patterns: [
      /\b(?:remind me|set a reminder|add (?:a )?task|create (?:a )?todo|schedule (?:a )?meeting|alarm for)\b/i,
      /(?:রিমাইন্ডার|মনে করিয়ে দিও|মনে করিয়ে দেবেন|কাজ যোগ|টাস্ক)/u,
      /\b(?:reminder dao|mone koriye dio|task add|schedule koro)\b/i,
      /(?:रिमाइंडर|याद दिलाना|याद दिला देना|टास्क जोड़ो)/u,
    ],
  },
  {
    intent: 'planning_or_goal',
    weight: 0.88,
    patterns: [
      /\b(?:help me plan|roadmap|strategy|my goal is|i want to build|i am planning|plan my|step[- ]by[- ]step plan)\b/i,
      /(?:পরিকল্পনা|রোডম্যাপ|লক্ষ্য|ধাপে ধাপে পরিকল্পনা|প্ল্যান করতে চাই)/u,
      /\b(?:plan korbo|plan koro|amar goal|roadmap banate)\b/i,
      /(?:योजना|रोडमैप|लक्ष्य|रणनीति|प्लान बनाना)/u,
    ],
  },
  {
    intent: 'preference_statement',
    weight: 0.86,
    patterns: [
      /\b(?:i (?:really )?(?:prefer|like|love|dislike|hate)|my favou?rite|my name is|i live in|i work as)\b/i,
      /(?:আমি\s+\S+.*পছন্দ করি|আমার প্রিয়|আমার নাম|আমি\s+\S+.*থাকি)/u,
      /\b(?:ami\s+.+\s*(?:pochondo kori|valobashi)|amar naam|amar basha)\b/i,
      /(?:मुझे\s+\S+.*पसंद है|मेरा पसंदीदा|मेरा नाम|मैं\s+\S+.*रहता हूँ)/u,
    ],
  },
  {
    intent: 'question',
    weight: 0.84,
    patterns: [
      /\?$/,
      /^(?:what|who|where|when|why|how|which|can you|could you|would you|do you|does|is there|are there|tell me)\b/i,
      /(?:কিভাবে|কীভাবে|কোথায়|কখন|কেন|কি হবে|কী হবে|কেমন|বলো তো|জানাও)\b/u,
      /\b(?:kemon|kothay|kivabe|keno|kokhon|ki vabe|ki hobe)\b/i,
      /(?:क्या|क्यों|कैसे|कब|कहाँ|कौन|बताइए|बताओ)\b/u,
    ],
  },
  {
    intent: 'greeting_or_casual',
    weight: 0.8,
    patterns: [
      /^(?:hi|hello|hey|good morning|good evening|good night|thanks|thank you|ok|okay|nice|assalamu alaikum|salam)\b/i,
      /^(?:হ্যালো|হাই|সালাম|আসসালামু আলাইকুম|কেমন আছো|কেমন আছেন|ধন্যবাদ|ঠিক আছে)/u,
      /^(?:assalamu alaikum|salam|kemon acho|kemon achen|dhonnobad|thik ache|hello|hi)\b/i,
      /^(?:नमस्ते|नमस्कार|हैलो|धन्यवाद|शुक्रिया|ठीक है)/u,
    ],
  },
];

/**
 * Local, deterministic, zero-cost multilingual intent and register detector.
 * Purely analytical: never executes actions or mutates/reads user memories.
 */
export class RuleBasedIntentDetector implements IIntentDetector {
  public readonly name = 'rule_based_intent_detector_v1';

  public detect(input: {
    text: string;
    preferredLanguage?: SupportedLanguage;
  }): IntentAnalysis {
    const trimmed = input.text.trim();
    const { register, isMixedLanguage, signals } = detectInputRegister(
      trimmed,
      input.preferredLanguage,
    );

    if (!trimmed) {
      return {
        intent: 'greeting_or_casual',
        confidence: 0.2,
        register,
        isMixedLanguage: false,
        signals: [...signals, 'intent:empty_fallback'],
      };
    }

    const looksLikeQuestion =
      /\?$/.test(trimmed) ||
      /^(?:do i|did i|should i|what do i|which do i|क्या मैं|আমি কি|ami ki)\b/iu.test(
        trimmed,
      );

    for (const rule of INTENT_RULES) {
      if (rule.intent === 'preference_statement' && looksLikeQuestion) {
        continue;
      }
      if (rule.patterns.some((p) => p.test(trimmed))) {
        return {
          intent: rule.intent,
          confidence: rule.weight,
          register,
          isMixedLanguage,
          signals: [...signals, `intent:${rule.intent}`],
        };
      }
    }

    // Safe uncertain fallback: do not guess high confidence on ambiguous prose
    return {
      intent: 'greeting_or_casual',
      confidence: 0.35,
      register,
      isMixedLanguage,
      signals: [...signals, 'intent:uncertain_fallback'],
    };
  }
}
