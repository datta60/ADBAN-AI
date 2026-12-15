import type { SupportedLanguage } from '../../core/constants';
import type {
  BanglishResponseMode,
  ProactivityLevel,
} from '../../db/repositories/user.repository';
import type {
  InputRegister,
  IntentAnalysis,
  UserIntent,
} from '../intelligence/intent.detector';

export interface AIMessageInput {
  role: 'system' | 'user' | 'assistant';
  content: string;
}

export interface AIIntelligenceMeta {
  detectedIntent: UserIntent;
  languageRegister: InputRegister;
  usedMemoryCount: number;
  inputMode: 'text' | 'voice';
  isMockEngine: boolean;
}

export interface AIGenerateRequest {
  userId: string;
  conversationId: string;
  language: SupportedLanguage;
  messages: AIMessageInput[];
  personality: {
    proactivityLevel: ProactivityLevel;
    banglishResponseMode: BanglishResponseMode;
  };
  intent?: IntentAnalysis;
  inputMode?: 'text' | 'voice';
  maxOutputTokens?: number;
}

export interface AIGenerateResult {
  content: string;
  provider: string;
  model: string;
  usage: {
    inputTokens: number;
    outputTokens: number;
  };
  finishReason: 'stop' | 'length';
  intelligenceMeta?: AIIntelligenceMeta;
}

export interface IAIProvider {
  readonly name: string;
  generateReply(request: AIGenerateRequest): Promise<AIGenerateResult>;
}
