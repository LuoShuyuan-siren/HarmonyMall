import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { relationalStore } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { CREATE_SCHEMA, SCHEMA_VERSION } from './Schema';

// All repository operations, including reads, use this queue. Do not nest calls.
export class Database {
  private store?: relationalStore.RdbStore;
  private queue: Promise<void> = Promise.resolve();
  private opening?: Promise<void>;

  initialize(context: common.Context): Promise<void> {
    if (!this.opening) {
      this.opening = this.open(context).catch((error: Error) => {
        this.opening = undefined;
        throw new Error('Database operation failed');
      });
    }
    return this.opening;
  }

  private async open(context: common.Context): Promise<void> {
    const store = await relationalStore.getRdbStore(context, {
      name: 'HarmonyMall.db', securityLevel: relationalStore.SecurityLevel.S3, encrypt: true
    });
    try {
      await store.execute('PRAGMA foreign_keys = ON');
      const foreignKeys = await store.execute('PRAGMA foreign_keys');
      if (foreignKeys !== 1) { throw new Error('Foreign key enforcement unavailable'); }
      if (store.version > SCHEMA_VERSION) { throw new Error('Database downgrade refused'); }
      if (store.version === 0) {
        store.beginTransaction();
        try {
          for (const statement of CREATE_SCHEMA) { await store.executeSql(statement); }
          store.version = SCHEMA_VERSION;
          store.commit();
        } catch (error) { store.rollBack(); throw new Error('Database operation failed'); }
      } else if (store.version !== SCHEMA_VERSION) {
        throw new Error('Missing migration');
      }
      this.store = store;
    } catch (error) {
      const failure = error as BusinessError;
      hilog.error(0x0000, 'MallDatabase', 'Initialization failed: %{public}d %{public}s', failure.code, failure.message);
      await store.close(); throw new Error('Database operation failed');
    }
  }

  run<T>(operation: (store: relationalStore.RdbStore) => Promise<T>): Promise<T> {
    const result = this.queue.then(async (): Promise<T> => {
      const store = this.store;
      if (!store) { throw new Error('Database not initialized'); }
      return operation(store);
    });
    this.queue = result.then(() => {}, () => {});
    return result;
  }

  transaction<T>(operation: (store: relationalStore.RdbStore) => Promise<T>): Promise<T> {
    return this.run(async (store: relationalStore.RdbStore): Promise<T> => {
      store.beginTransaction();
      try {
        const result = await operation(store);
        store.commit();
        return result;
      } catch (error) { store.rollBack(); throw new Error('Database operation failed'); }
    });
  }
}
