import type { SupportedLanguage } from '../../core/constants';
import type {
  BanglishResponseMode,
  ProactivityLevel,
} from '../../db/repositories/user.repository';

export interface AIMessageInput {
  role: 'system' | 'user' | 'assistant';
  content: string;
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
}

export interface IAIProvider {
  readonly name: string;
  generateReply(request: AIGenerateRequest): Promise<AIGenerateResult>;
}
