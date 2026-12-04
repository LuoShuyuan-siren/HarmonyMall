import { SessionSnapshot } from '../models/Models';
import { Database } from './database/Database';

export class SessionContext {
  private listeners: Set<() => void> = new Set();
  subscribe(listener: () => void): void { this.listeners.add(listener); }
  unsubscribe(listener: () => void): void { this.listeners.delete(listener); }
  private userId?: string;
  private generation: number = 0;
  private database: Database;
  constructor(database: Database) { this.database = database; }
  current(): SessionSnapshot { return { userId: this.userId, generation: this.generation }; }
  isCurrent(snapshot: SessionSnapshot): boolean {
    return snapshot.generation === this.generation && snapshot.userId === this.userId;
  }
  // Account service calls after credential verification; serialized with database writes.
  async replace(userId?: string): Promise<void> {
    await this.database.run(async (): Promise<void> => {
      this.userId = userId;
      this.generation++;
      this.listeners.forEach((listener: () => void) => { listener(); });
    });
  }
}
