import type { Logger } from '../../config/logger';
import type { SupportedLanguage } from '../../core/constants';
import { NotFoundError, ServiceUnavailableError } from '../../core/errors';
import type { MongoAtlasAdapter } from '../../db/mongoClient';
import {
  ConversationRepository,
  toPublicConversation,
  type PublicConversation,
} from '../../db/repositories/conversation.repository';
import { MemoryRepository } from '../../db/repositories/memory.repository';
import { MemorySettingsRepository } from '../../db/repositories/memorySettings.repository';
import {
  MessageRepository,
  toPublicMessage,
  type MessageInputMode,
  type PublicMessage,
} from '../../db/repositories/message.repository';
import { UserRepository } from '../../db/repositories/user.repository';
import type { AIIntelligenceMeta, IAIProvider } from '../ai/ai.provider';
import { ConversationContextBuilder } from '../intelligence/context.builder';
import {
  RuleBasedIntentDetector,
  type IIntentDetector,
  type IntentAnalysis,
} from '../intelligence/intent.detector';
import { MemoryIngestionService } from '../memory/memory.extractor';
import {
  MongoMemoryRetriever,
  type IMemoryRetriever,
} from '../memory/memory.retriever';

function buildDefaultTitle(content: string): string {
  const normalized = content.replace(/\s+/g, ' ').trim();
  if (normalized.length <= 48) return normalized;
  return `${normalized.slice(0, 45)}...`;
}

export class ChatService {
  constructor(
    private readonly dbAdapter: MongoAtlasAdapter,
    private readonly aiProvider: IAIProvider,
    private readonly options?: {
      logger?: Logger;
      memoryRetriever?: IMemoryRetriever;
      memoryIngestion?: MemoryIngestionService;
      intentDetector?: IIntentDetector;
      contextBuilder?: ConversationContextBuilder;
    },
  ) {}

  private getRepos() {
    if (!this.dbAdapter.isConnected()) {
      throw new ServiceUnavailableError();
    }
    const db = this.dbAdapter.getDb();
    return {
      users: new UserRepository(db),
      conversations: new ConversationRepository(db),
      messages: new MessageRepository(db),
      memories: new MemoryRepository(db),
      memorySettings: new MemorySettingsRepository(db),
    };
  }

  public async createConversation(input: {
    userId: string;
    title?: string;
    language: SupportedLanguage;
  }): Promise<PublicConversation> {
    const { conversations } = this.getRepos();
    const defaultTitle =
      input.language === 'bn'
        ? 'নতুন কথোপকথন'
        : input.language === 'hi'
          ? 'नई बातचीत'
          : 'New Conversation';

    const created = await conversations.create({
      userId: input.userId,
      title: input.title ?? defaultTitle,
      language: input.language,
    });
    return toPublicConversation(created);
  }

  public async listConversations(input: {
    userId: string;
    limit: number;
    cursor?: Date;
    pinnedOnly?: boolean;
    query?: string;
  }): Promise<{ conversations: PublicConversation[]; nextCursor: string | null }> {
    const { conversations } = this.getRepos();
    const result = await conversations.listForUser(input);
    return {
      conversations: result.items.map(toPublicConversation),
      nextCursor: result.nextCursor,
    };
  }

  public async getConversationWithMessages(input: {
    conversationId: string;
    userId: string;
    limit: number;
  }): Promise<{ conversation: PublicConversation; messages: PublicMessage[] }> {
    const { conversations, messages } = this.getRepos();
    const conv = await conversations.findOwnedById(
      input.conversationId,
      input.userId,
    );
    if (!conv) {
      throw new NotFoundError(
        'CONVERSATION_NOT_FOUND',
        'Conversation not found.',
      );
    }

    const msgRows = await messages.listByConversation({
      conversationId: input.conversationId,
      userId: input.userId,
      limit: input.limit,
    });

    return {
      conversation: toPublicConversation(conv),
      messages: msgRows.map(toPublicMessage),
    };
  }

  public async updateConversation(input: {
    conversationId: string;
    userId: string;
    title?: string;
    isPinned?: boolean;
  }): Promise<PublicConversation> {
    const { conversations } = this.getRepos();
    const updated = await conversations.updateOwned(
      input.conversationId,
      input.userId,
      { title: input.title, isPinned: input.isPinned },
    );
    if (!updated) {
      throw new NotFoundError(
        'CONVERSATION_NOT_FOUND',
        'Conversation not found.',
      );
    }
    return toPublicConversation(updated);
  }

  public async deleteConversation(input: {
    conversationId: string;
    userId: string;
  }): Promise<void> {
    const { conversations, messages } = this.getRepos();
    const deleted = await conversations.softDeleteOwned(
      input.conversationId,
      input.userId,
    );
    if (!deleted) {
      throw new NotFoundError(
        'CONVERSATION_NOT_FOUND',
        'Conversation not found.',
      );
    }
    await messages.softDeleteByConversation(input.conversationId, input.userId);
  }

  public async sendMessage(input: {
    userId: string;
    conversationId?: string;
    content: string;
    language: SupportedLanguage;
    inputMode?: MessageInputMode;
  }): Promise<{
    conversation: PublicConversation;
    userMessage: PublicMessage;
    assistantMessage: PublicMessage;
    memoryEvents?: { savedCount: number; pendingConsentCount: number };
    intelligenceMeta?: AIIntelligenceMeta;
  }> {
    const {
      users,
      conversations,
      messages,
      memories,
      memorySettings,
    } = this.getRepos();
    const userDoc = await users.findById(input.userId);
    const personality = {
      proactivityLevel: userDoc?.preferences.proactivityLevel ?? 'balanced',
      banglishResponseMode:
        userDoc?.preferences.banglishResponseMode ?? 'bangla_script',
    };

    let conv = input.conversationId
      ? await conversations.findOwnedById(input.conversationId, input.userId)
      : null;

    if (input.conversationId && !conv) {
      throw new NotFoundError(
        'CONVERSATION_NOT_FOUND',
        'Conversation not found.',
      );
    }

    const inputMode: MessageInputMode = input.inputMode ?? 'text';
    const existingConvId = conv?._id.toHexString();
    const contextHistory = existingConvId
      ? await messages.listRecentContext(existingConvId, input.userId, 16)
      : [];

    // Advisory intent & register detection (never executes actions or mutates memories)
    let intentAnalysis: IntentAnalysis | undefined;
    try {
      const detector =
        this.options?.intentDetector ?? new RuleBasedIntentDetector();
      intentAnalysis = detector.detect({
        text: input.content,
        preferredLanguage: input.language,
      });
    } catch (error) {
      this.options?.logger?.warn(
        'Intent detection skipped due to error.',
        {
          userId: input.userId,
          errorName: error instanceof Error ? error.name : 'UnknownError',
        },
      );
    }

    // Retrieve personal memories safely; retrieval errors must never break chat.
    let memoryContext = '';
    try {
      const retriever =
        this.options?.memoryRetriever ??
        new MongoMemoryRetriever(memories, memorySettings);
      const retrieved = await retriever.retrieve({
        userId: input.userId,
        query: input.content,
        language: input.language,
        intent: intentAnalysis,
      });
      memoryContext = retrieved.formattedContext;
    } catch (error) {
      this.options?.logger?.warn(
        'Personal memory retrieval skipped due to error.',
        {
          userId: input.userId,
          errorName: error instanceof Error ? error.name : 'UnknownError',
        },
      );
    }

    const contextBuilder =
      this.options?.contextBuilder ?? new ConversationContextBuilder();
    const builtContext = contextBuilder.build({
      recentHistory: contextHistory.map((m) => ({
        role: m.role,
        content: m.content,
      })),
      currentUserMessage: input.content,
      memoryContext,
      intentAnalysis,
    });

    // Generate AI reply before persisting records so AI failures leave zero
    // orphaned conversations or partial message turns in MongoDB.
    const aiResult = await this.aiProvider.generateReply({
      userId: input.userId,
      conversationId: existingConvId ?? 'new',
      language: input.language,
      messages: builtContext.messages,
      personality,
      intent: intentAnalysis,
      inputMode,
    });

    if (!conv) {
      conv = await conversations.create({
        userId: input.userId,
        title: buildDefaultTitle(input.content),
        language: input.language,
      });
    }

    const convId = conv._id.toHexString();
    const userMsgDoc = await messages.appendMessage({
      conversationId: convId,
      userId: input.userId,
      role: 'user',
      content: input.content,
      language: input.language,
      inputMode,
    });

    const assistantMsgDoc = await messages.appendMessage({
      conversationId: convId,
      userId: input.userId,
      role: 'assistant',
      content: aiResult.content,
      language: input.language,
      inputMode,
      aiMeta: {
        provider: aiResult.provider,
        model: aiResult.model,
        inputTokens: aiResult.usage.inputTokens,
        outputTokens: aiResult.usage.outputTokens,
      },
    });

    const updatedConv =
      (await conversations.recordExchange(
        convId,
        input.userId,
        aiResult.content,
        2,
      )) ?? conv;

    // Extract personal memories only after a successful turn; never fail the reply.
    let memoryEvents:
      | { savedCount: number; pendingConsentCount: number }
      | undefined;
    try {
      const ingestion =
        this.options?.memoryIngestion ??
        new MemoryIngestionService(memories, memorySettings);
      const outcome = await ingestion.ingestFromTurn({
        userId: input.userId,
        text: input.content,
        language: input.language,
        sourceType: inputMode === 'voice' ? 'voice' : 'chat',
        conversationId: convId,
        messageId: userMsgDoc._id.toHexString(),
      });
      if (outcome.saved.length > 0 || outcome.pendingConsent.length > 0) {
        memoryEvents = {
          savedCount: outcome.saved.length,
          pendingConsentCount: outcome.pendingConsent.length,
        };
      }
    } catch (error) {
      this.options?.logger?.warn(
        'Post-turn personal memory extraction skipped due to error.',
        {
          userId: input.userId,
          errorName: error instanceof Error ? error.name : 'UnknownError',
        },
      );
    }

    return {
      conversation: toPublicConversation(updatedConv),
      userMessage: toPublicMessage(userMsgDoc),
      assistantMessage: toPublicMessage(assistantMsgDoc),
      ...(memoryEvents ? { memoryEvents } : {}),
      ...(aiResult.intelligenceMeta
        ? { intelligenceMeta: aiResult.intelligenceMeta }
        : {}),
    };
  }
}
