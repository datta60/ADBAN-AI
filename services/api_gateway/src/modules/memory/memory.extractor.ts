import type { SupportedLanguage } from '../../core/constants';
import {
  MemoryRepository,
  type MemoryCategory,
  type MemoryDocument,
  type MemorySourceType,
} from '../../db/repositories/memory.repository';
import { MemorySettingsRepository } from '../../db/repositories/memorySettings.repository';
import {
  containsSecretOrCredential,
  isSensitivePersonalInfo,
  tokenizeMultilingual,
} from './memory.privacy';

export interface ExtractedMemoryCandidate {
  category: MemoryCategory;
  content: string;
  normalizedKey: string;
  keywords: string[];
  language: SupportedLanguage;
  confidence: number;
  isSensitive: boolean;
}

export interface IMemoryExtractor {
  readonly name: string;
  extractCandidates(input: {
    text: string;
    language: SupportedLanguage;
  }): ExtractedMemoryCandidate[];
}

export interface MemoryExtractionOutcome {
  saved: MemoryDocument[];
  pendingConsent: MemoryDocument[];
  supersededIds: string[];
  skippedReason?:
    | 'empty'
    | 'memory_disabled'
    | 'secret_blocked'
    | 'auto_extract_disabled'
    | 'no_candidates';
}

interface ExtractionRule {
  category: MemoryCategory;
  keyPrefix: string;
  confidence: number;
  pattern: RegExp;
  formatContent: (match: RegExpMatchArray) => string;
}

const QUESTION_OR_TEMPORARY_PATTERNS: RegExp[] = [
  /\?$/,
  /^(?:what|who|where|when|why|how|can you|could you|do you|please|tell me)\b/i,
  /^(?:কি|কী|কে|কোথায়|কখন|কেন|কিভাবে|কীভাবে|বলো|বলুন)\b/u,
  /^(?:क्या|कौन|कहाँ|कब|क्यों|कैसे|बताओ|बताइए)\b/u,
  /\b(?:right now|currently feeling|maybe|i guess|i think maybe|today i am tired|আজকে খুব|अभी मैं)\b/iu,
];

const EXTRACTION_RULES: ExtractionRule[] = [
  // English — Profile
  {
    category: 'profile',
    keyPrefix: 'profile:name',
    confidence: 0.95,
    pattern: /\bmy name is\s+([A-Za-z][A-Za-z .'-]{1,40})(?:[.!,]|$)/i,
    formatContent: (m) => `User's name is ${m[1]!.trim()}.`,
  },
  {
    category: 'profile',
    keyPrefix: 'profile:location',
    confidence: 0.92,
    pattern: /\bi live in\s+([^.!?\n]{2,60})(?:[.!]|$)/i,
    formatContent: (m) => `Lives in ${m[1]!.trim()}.`,
  },
  {
    category: 'profile',
    keyPrefix: 'profile:occupation',
    confidence: 0.9,
    pattern: /\bi work as (?:a |an )?([^.!?\n]{2,60})(?:[.!]|$)/i,
    formatContent: (m) => `Works as ${m[1]!.trim()}.`,
  },
  // English — Preferences
  {
    category: 'preference',
    keyPrefix: 'preference:general',
    confidence: 0.88,
    pattern: /\bi (?:really )?(?:prefer|like|love)\s+([^.!?\n]{2,80})(?:[.!]|$)/i,
    formatContent: (m) => `Prefers ${m[1]!.trim()}.`,
  },
  {
    category: 'preference',
    keyPrefix: 'preference:favorite',
    confidence: 0.9,
    pattern: /\bmy favou?rite\s+([A-Za-z ]{2,30})\s+is\s+([^.!?\n]{1,60})(?:[.!]|$)/i,
    formatContent: (m) => `Favorite ${m[1]!.trim()} is ${m[2]!.trim()}.`,
  },
  // English — Routines
  {
    category: 'routine',
    keyPrefix: 'routine:daily',
    confidence: 0.86,
    pattern: /\b(?:every morning|every day|usually)\s+i\s+([^.!?\n]{3,90})(?:[.!]|$)/i,
    formatContent: (m) => `Routine: ${m[1]!.trim()}.`,
  },
  // English — Projects
  {
    category: 'project',
    keyPrefix: 'project:active',
    confidence: 0.9,
    pattern: /\bi am (?:building|working on|developing)\s+([^.!?\n]{3,90})(?:[.!]|$)/i,
    formatContent: (m) => `Working on project: ${m[1]!.trim()}.`,
  },
  // English — Explicit facts
  {
    category: 'fact',
    keyPrefix: 'fact:remember',
    confidence: 0.92,
    pattern: /\bremember (?:that\s+)?([^.!?\n]{3,120})(?:[.!]|$)/i,
    formatContent: (m) => m[1]!.trim(),
  },

  // Bangla (বাংলা)
  {
    category: 'profile',
    keyPrefix: 'profile:name',
    confidence: 0.95,
    pattern: /আমার নাম\s+([^\n।,!?.]{2,40})/u,
    formatContent: (m) => `ব্যবহারকারীর নাম ${m[1]!.trim()}।`,
  },
  {
    category: 'profile',
    keyPrefix: 'profile:location',
    confidence: 0.92,
    pattern: /আমি\s+([^\n।,!?]{2,50}?)(?:-\s*এ|এ|তে)\s+থাকি/u,
    formatContent: (m) => `${m[1]!.trim()}-এ থাকেন।`,
  },
  {
    category: 'preference',
    keyPrefix: 'preference:general',
    confidence: 0.88,
    pattern: /আমি\s+([^\n।,!?]{2,70}?)\s+পছন্দ করি/u,
    formatContent: (m) => `${m[1]!.trim()} পছন্দ করেন।`,
  },
  {
    category: 'routine',
    keyPrefix: 'routine:daily',
    confidence: 0.86,
    pattern: /আমি প্রতিদিন\s+([^\n।,!?]{3,80})/u,
    formatContent: (m) => `দৈনন্দিন অভ্যাস: ${m[1]!.trim()}।`,
  },
  {
    category: 'project',
    keyPrefix: 'project:active',
    confidence: 0.9,
    pattern: /আমি\s+([^\n।,!?]{2,70}?)\s+নিয়ে কাজ করছি/u,
    formatContent: (m) => `প্রজেক্ট: ${m[1]!.trim()}।`,
  },
  {
    category: 'fact',
    keyPrefix: 'fact:remember',
    confidence: 0.92,
    pattern: /(?:মনে রেখো|মনে রাখবে)\s+([^\n।!?]{3,120})/u,
    formatContent: (m) => m[1]!.trim(),
  },

  // Banglish
  {
    category: 'profile',
    keyPrefix: 'profile:name',
    confidence: 0.94,
    pattern: /\bamar naam\s+([A-Za-z][A-Za-z .'-]{1,40})(?:[.!,]|$)/i,
    formatContent: (m) => `User's name is ${m[1]!.trim()}.`,
  },
  {
    category: 'profile',
    keyPrefix: 'profile:location',
    confidence: 0.9,
    pattern: /\b(?:amar basha|ami)\s+([A-Za-z][A-Za-z .'-]{1,40}?)(?:\s+e thaki|\s+te thaki|$)/i,
    formatContent: (m) => `Lives in ${m[1]!.trim()}.`,
  },
  {
    category: 'preference',
    keyPrefix: 'preference:general',
    confidence: 0.87,
    pattern: /\bami\s+([^.!?\n]{2,70}?)\s+(?:pochondo kori|valobashi)\b/i,
    formatContent: (m) => `Prefers ${m[1]!.trim()}.`,
  },
  {
    category: 'project',
    keyPrefix: 'project:active',
    confidence: 0.88,
    pattern: /\bami\s+([^.!?\n]{2,70}?)\s+niye kaj korchi\b/i,
    formatContent: (m) => `Working on project: ${m[1]!.trim()}.`,
  },
  {
    category: 'fact',
    keyPrefix: 'fact:remember',
    confidence: 0.9,
    pattern: /\bmone (?:rekho|rakhbe)\s+([^.!?\n]{3,120})/i,
    formatContent: (m) => m[1]!.trim(),
  },

  // Hindi (हिन्दी)
  {
    category: 'profile',
    keyPrefix: 'profile:name',
    confidence: 0.95,
    pattern: /मेरा नाम\s+([^\n।,!?.]{2,40})/u,
    formatContent: (m) => `उपयोगकर्ता का नाम ${m[1]!.trim()} है।`,
  },
  {
    category: 'profile',
    keyPrefix: 'profile:location',
    confidence: 0.92,
    pattern: /मैं\s+([^\n।,!?]{2,50}?)\s+में रहता हूँ/u,
    formatContent: (m) => `${m[1]!.trim()} में रहते हैं।`,
  },
  {
    category: 'preference',
    keyPrefix: 'preference:general',
    confidence: 0.88,
    pattern: /मुझे\s+([^\n।,!?]{2,70}?)\s+पसंद है/u,
    formatContent: (m) => `${m[1]!.trim()} पसंद है।`,
  },
  {
    category: 'routine',
    keyPrefix: 'routine:daily',
    confidence: 0.86,
    pattern: /मैं रोज़\s+([^\n।,!?]{3,80})/u,
    formatContent: (m) => `दैनिक दिनचर्या: ${m[1]!.trim()}।`,
  },
  {
    category: 'project',
    keyPrefix: 'project:active',
    confidence: 0.9,
    pattern: /मैं\s+([^\n।,!?]{2,70}?)\s+पर काम कर रहा हूँ/u,
    formatContent: (m) => `प्रोजेक्ट: ${m[1]!.trim()}।`,
  },
  {
    category: 'fact',
    keyPrefix: 'fact:remember',
    confidence: 0.92,
    pattern: /(?:याद रखना|याद रखो)\s+([^\n।!?]{3,120})/u,
    formatContent: (m) => m[1]!.trim(),
  },
];

function buildNormalizedKey(
  keyPrefix: string,
  content: string,
): string {
  // Singleton keys like profile:name / profile:location collide on keyPrefix
  // so conflicting updates supersede older values cleanly.
  if (keyPrefix === 'profile:name' || keyPrefix === 'profile:location' || keyPrefix === 'profile:occupation') {
    return keyPrefix;
  }
  const tokens = tokenizeMultilingual(content).slice(0, 3);
  return tokens.length > 0 ? `${keyPrefix}:${tokens.join('_')}` : keyPrefix;
}

export class RuleBasedMemoryExtractor implements IMemoryExtractor {
  public readonly name = 'rule_based_multilingual_v1';

  public extractCandidates(input: {
    text: string;
    language: SupportedLanguage;
  }): ExtractedMemoryCandidate[] {
    const raw = input.text.trim();
    if (raw.length < 4) return [];

    // Hard block secrets before any pattern matching
    if (containsSecretOrCredential(raw)) {
      return [];
    }

    // Ignore generic questions or ephemeral chatter
    if (QUESTION_OR_TEMPORARY_PATTERNS.some((p) => p.test(raw))) {
      return [];
    }

    const sensitive = isSensitivePersonalInfo(raw);
    const seenKeys = new Set<string>();
    const candidates: ExtractedMemoryCandidate[] = [];

    for (const rule of EXTRACTION_RULES) {
      const match = raw.match(rule.pattern);
      if (!match) continue;

      const content = rule.formatContent(match).trim().slice(0, 500);
      if (content.length < 3 || containsSecretOrCredential(content)) {
        continue;
      }

      const normalizedKey = buildNormalizedKey(rule.keyPrefix, content);
      if (seenKeys.has(normalizedKey)) continue;
      seenKeys.add(normalizedKey);

      candidates.push({
        category: rule.category,
        content,
        normalizedKey,
        keywords: tokenizeMultilingual(content, input.language),
        language: input.language,
        confidence: rule.confidence,
        isSensitive: sensitive || isSensitivePersonalInfo(content),
      });
    }

    // If user explicitly provided sensitive PII without a specific prefix rule,
    // still capture a conservative pending-consent candidate if it starts with "my ... is".
    if (candidates.length === 0 && sensitive && /\b(?:my|আমার|amar|मेरा)\b/iu.test(raw)) {
      const content = raw.slice(0, 500);
      candidates.push({
        category: 'fact',
        content,
        normalizedKey: buildNormalizedKey('fact:sensitive', content),
        keywords: tokenizeMultilingual(content, input.language),
        language: input.language,
        confidence: 0.75,
        isSensitive: true,
      });
    }

    return candidates;
  }
}

export class MemoryIngestionService {
  constructor(
    private readonly memoryRepo: MemoryRepository,
    private readonly settingsRepo: MemorySettingsRepository,
    private readonly extractor: IMemoryExtractor = new RuleBasedMemoryExtractor(),
  ) {}

  public async ingestFromTurn(input: {
    userId: string;
    text: string;
    language: SupportedLanguage;
    sourceType: MemorySourceType;
    conversationId?: string;
    messageId?: string;
  }): Promise<MemoryExtractionOutcome> {
    const trimmed = input.text.trim();
    if (!trimmed) {
      return {
        saved: [],
        pendingConsent: [],
        supersededIds: [],
        skippedReason: 'empty',
      };
    }

    const settings = await this.settingsRepo.getForUser(input.userId);
    if (!settings.memoryEnabled) {
      return {
        saved: [],
        pendingConsent: [],
        supersededIds: [],
        skippedReason: 'memory_disabled',
      };
    }

    if (containsSecretOrCredential(trimmed)) {
      return {
        saved: [],
        pendingConsent: [],
        supersededIds: [],
        skippedReason: 'secret_blocked',
      };
    }

    if (!settings.autoExtractEnabled) {
      return {
        saved: [],
        pendingConsent: [],
        supersededIds: [],
        skippedReason: 'auto_extract_disabled',
      };
    }

    const candidates = this.extractor.extractCandidates({
      text: trimmed,
      language: input.language,
    });

    if (candidates.length === 0) {
      return {
        saved: [],
        pendingConsent: [],
        supersededIds: [],
        skippedReason: 'no_candidates',
      };
    }

    const expiresAt =
      settings.retentionDays !== null && settings.retentionDays > 0
        ? new Date(Date.now() + settings.retentionDays * 86_400_000)
        : null;

    const saved: MemoryDocument[] = [];
    const pendingConsent: MemoryDocument[] = [];
    const supersededIds: string[] = [];

    for (const candidate of candidates) {
      const existing = await this.memoryRepo.findByNormalizedKey({
        userId: input.userId,
        normalizedKey: candidate.normalizedKey,
        statuses: ['active', 'pending_consent'],
      });

      const exactDuplicate = existing.find(
        (m) => m.content.trim().toLowerCase() === candidate.content.toLowerCase(),
      );
      if (exactDuplicate) {
        await this.memoryRepo.updateOwned(
          exactDuplicate._id.toHexString(),
          input.userId,
          { confidence: Math.max(exactDuplicate.confidence, candidate.confidence) },
        );
        continue;
      }

      const activeConflicts = existing.filter((m) => m.status === 'active');
      const hasPinnedConflict = activeConflicts.some((m) => m.isPinned);

      // Sensitive memories MUST ALWAYS be pending_consent regardless of settings.
      // Conflicts with pinned memories also route to pending_consent so pinned
      // memories are never silently overwritten.
      const targetStatus =
        candidate.isSensitive || hasPinnedConflict ? 'pending_consent' : 'active';

      const created = await this.memoryRepo.create({
        userId: input.userId,
        category: candidate.category,
        content: candidate.content,
        normalizedKey: candidate.normalizedKey,
        keywords: candidate.keywords,
        language: candidate.language,
        sourceType: input.sourceType,
        sourceConversationId: input.conversationId,
        sourceMessageId: input.messageId,
        confidence: candidate.confidence,
        status: targetStatus,
        isSensitive: candidate.isSensitive,
        expiresAt,
      });

      if (targetStatus === 'pending_consent') {
        pendingConsent.push(created);
      } else {
        saved.push(created);
        for (const oldDoc of activeConflicts) {
          if (!oldDoc.isPinned) {
            await this.memoryRepo.updateOwned(
              oldDoc._id.toHexString(),
              input.userId,
              {
                status: 'superseded',
                supersededById: created._id.toHexString(),
              },
            );
            supersededIds.push(oldDoc._id.toHexString());
          }
        }
      }
    }

    return { saved, pendingConsent, supersededIds };
  }
}
