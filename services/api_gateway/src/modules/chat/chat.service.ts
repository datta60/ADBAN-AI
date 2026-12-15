import type { SupportedLanguage } from '../../core/constants';
import { NotFoundError, ServiceUnavailableError } from '../../core/errors';
import type { MongoAtlasAdapter } from '../../db/mongoClient';
import {
  ConversationRepository,
  toPublicConversation,
  type PublicConversation,
} from '../../db/repositories/conversation.repository';
import {
  MessageRepository,
  toPublicMessage,
  type MessageInputMode,
  type PublicMessage,
} from '../../db/repositories/message.repository';
import { UserRepository } from '../../db/repositories/user.repository';
import type { IAIProvider } from '../ai/ai.provider';

function buildDefaultTitle(content: string): string {
  const normalized = content.replace(/\s+/g, ' ').trim();
  if (normalized.length <= 48) return normalized;
  return `${normalized.slice(0, 45)}...`;
}

export class ChatService {
  constructor(
    private readonly dbAdapter: MongoAtlasAdapter,
    private readonly aiProvider: IAIProvider,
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
  }> {
    const { users, conversations, messages } = this.getRepos();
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

    const existingConvId = conv?._id.toHexString();
    const contextHistory = existingConvId
      ? await messages.listRecentContext(existingConvId, input.userId, 16)
      : [];

    // Generate AI reply before persisting records so AI failures leave zero
    // orphaned conversations or partial message turns in MongoDB.
    const aiResult = await this.aiProvider.generateReply({
      userId: input.userId,
      conversationId: existingConvId ?? 'new',
      language: input.language,
      messages: [
        ...contextHistory.map((m) => ({
          role: m.role,
          content: m.content,
        })),
        { role: 'user', content: input.content },
      ],
      personality,
    });

    if (!conv) {
      conv = await conversations.create({
        userId: input.userId,
        title: buildDefaultTitle(input.content),
        language: input.language,
      });
    }

    const convId = conv._id.toHexString();
    const inputMode: MessageInputMode = input.inputMode ?? 'text';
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

    return {
      conversation: toPublicConversation(updatedConv),
      userMessage: toPublicMessage(userMsgDoc),
      assistantMessage: toPublicMessage(assistantMsgDoc),
    };
  }
}
