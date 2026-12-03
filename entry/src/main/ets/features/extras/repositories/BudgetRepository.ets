import { relationalStore } from '@kit.ArkData';
import { Database } from '../../../infrastructure/database/Database';
import { SessionContext } from '../../../infrastructure/SessionContext';
import { Budget, SessionSnapshot } from '../../../models/Models';

export class BudgetRepository {
  private database: Database;
  private session: SessionContext;
  constructor(database: Database, session: SessionContext) { this.database = database; this.session = session; }

  private userId(snapshot: SessionSnapshot): string {
    if (!snapshot.userId || !this.session.isCurrent(snapshot)) { throw new Error('Session changed'); }
    return snapshot.userId;
  }

  private async read(store: relationalStore.RdbStore, userId: string, month: string): Promise<Budget | undefined> {
    const rows = await store.querySql('SELECT limit_cents, updated_at FROM budgets WHERE user_id = ? AND month = ?', [userId, month]);
    try {
      if (!rows.goToNextRow()) { return undefined; }
      return { userId: userId, month: month, limitCents: rows.getLong(0), updatedAt: rows.getLong(1) };
    } finally { rows.close(); }
  }

  async find(snapshot: SessionSnapshot, month: string): Promise<Budget | undefined> {
    return this.database.run(async (store: relationalStore.RdbStore): Promise<Budget | undefined> => {
      return this.read(store, this.userId(snapshot), month);
    });
  }

  async save(snapshot: SessionSnapshot, month: string, cents: number): Promise<Budget> {
    return this.database.transaction(async (store: relationalStore.RdbStore): Promise<Budget> => {
      const userId: string = this.userId(snapshot);
      const current: Budget | undefined = await this.read(store, userId, month);
      const now: number = Date.now();
      if (current === undefined) {
        await store.executeSql('INSERT INTO budgets (user_id, month, limit_cents, updated_at) VALUES (?, ?, ?, ?)',
          [userId, month, cents, now]);
      } else {
        await store.executeSql('UPDATE budgets SET limit_cents = ?, updated_at = ? WHERE user_id = ? AND month = ?',
          [cents, now, userId, month]);
      }
      const saved: Budget | undefined = await this.read(store, userId, month);
      if (saved === undefined || saved.limitCents !== cents) { throw new Error('Budget write failed'); }
      return saved;
    });
  }
}
