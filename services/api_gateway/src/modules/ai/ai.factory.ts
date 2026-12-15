import type { AppEnv } from '../../config/env';
import type { IAIProvider } from './ai.provider';
import { MockAIProvider } from './mock.provider';

export function createAIProvider(env: AppEnv): IAIProvider {
  switch (env.AI_PROVIDER) {
    case 'mock':
    default:
      return new MockAIProvider();
  }
}
