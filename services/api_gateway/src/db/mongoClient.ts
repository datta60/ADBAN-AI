/**
 * MongoDB Atlas integration structure (Phase 1 placeholder).
 *
 * Phase 1 rule: Do not provision or connect paid cloud infrastructure.
 * In Phase 2+, this adapter will initialize the MongoDB driver against
 * an explicit MONGODB_URI (starting on M0 Free Tier).
 */
export type DatabaseConnectionState = 'not_configured' | 'disconnected' | 'connected';

export interface DatabaseStatus {
  provider: 'mongodb_atlas';
  state: DatabaseConnectionState;
  phaseNote: string;
}

export class MongoAtlasAdapter {
  private state: DatabaseConnectionState = 'not_configured';

  constructor(private readonly mongoUri?: string) {
    this.state = mongoUri ? 'disconnected' : 'not_configured';
  }

  public async initialize(): Promise<void> {
    if (!this.mongoUri) {
      this.state = 'not_configured';
      return;
    }
    // Phase 1 keeps database connections inactive unless explicitly enabled in Phase 2+.
    this.state = 'disconnected';
  }

  public getStatus(): DatabaseStatus {
    return {
      provider: 'mongodb_atlas',
      state: this.state,
      phaseNote: 'Phase 1 runs in local stub mode without external cloud database provisioning.',
    };
  }
}
