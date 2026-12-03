import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';

export class CatalogHistoryStore {
  private store?: preferences.Preferences;
  private cache: Map<string, string[]> = new Map();
  private pending: Promise<void> = Promise.resolve();

  async initialize(context: common.Context): Promise<void> {
    try {
      this.store = await preferences.getPreferences(context, { name: 'HarmonyMallCatalogHistory' });
    } catch (error) {
      // History remains usable in memory if local storage cannot be opened.
    }
  }

  key(kind: string, userId?: string): string {
    return kind + (userId === undefined ? ':guest' : ':user:' + userId);
  }

  read(key: string, limit: number): Promise<string[]> {
    return this.run(key, limit);
  }

  update(key: string, limit: number, change: (items: string[]) => string[]): Promise<string[]> {
    return this.run(key, limit, change);
  }

  private run(key: string, limit: number, change?: (items: string[]) => string[]): Promise<string[]> {
    const operation = this.pending.then(async (): Promise<string[]> => {
      const items = this.cache.get(key) ?? await this.load(key, limit);
      const next = change ? change(items).slice(0, limit) : items;
      this.cache.set(key, next);
      if (change && this.store) {
        try {
          await this.store.put(key, JSON.stringify(next));
          await this.store.flush();
        } catch (error) {
          // Keep the current process's history when a write fails.
        }
      }
      return next.slice();
    });
    this.pending = operation.then(() => {}, () => {});
    return operation;
  }

  private async load(key: string, limit: number): Promise<string[]> {
    if (this.store) {
      try {
        const value = await this.store.get(key, '[]');
        if (typeof value === 'string') {
          const items = JSON.parse(value) as string[];
          if (Array.isArray(items)) {
            return items.filter((item: string) => typeof item === 'string' && item.trim().length > 0).slice(0, limit);
          }
        }
      } catch (error) {
        // Invalid or unavailable history starts empty.
      }
    }
    return [];
  }
}

export const catalogHistoryStore = new CatalogHistoryStore();
