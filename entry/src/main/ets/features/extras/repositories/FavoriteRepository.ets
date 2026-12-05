import { relationalStore } from '@kit.ArkData';
import { Database } from '../../../infrastructure/database/Database';
import { SessionContext } from '../../../infrastructure/SessionContext';
import { PageResult, Pagination, Product, SessionSnapshot } from '../../../models/Models';

export class FavoriteRepository {
  private readonly database: Database;
  private readonly session: SessionContext;

  constructor(database: Database, session: SessionContext) {
    this.database = database;
    this.session = session;
  }

  private userIdFor(snapshot: SessionSnapshot): string {
    if (!snapshot.userId || !this.session.isCurrent(snapshot)) {
      throw new Error('Session changed');
    }
    return snapshot.userId;
  }

  async list(snapshot: SessionSnapshot, query: Pagination): Promise<PageResult<Product>> {
    const offset: number = (query.page - 1) * query.pageSize;
    return this.database.run(async (store: relationalStore.RdbStore): Promise<PageResult<Product>> => {
      const userId: string = this.userIdFor(snapshot);
      const sql: string = 'SELECT p.id, p.category_id, p.name, p.description, p.price_cents, ' +
        'p.image_key, p.is_active, p.sort_order, p.updated_at ' +
        'FROM favorites f JOIN products p ON p.id = f.product_id ' +
        'WHERE f.user_id = ? ORDER BY f.created_at DESC, f.product_id DESC LIMIT ? OFFSET ?';
      const result: relationalStore.ResultSet = await store.querySql(sql, [userId, query.pageSize + 1, offset]);
      try {
        const items: Product[] = [];
        while (result.goToNextRow()) {
          if (items.length === query.pageSize) {
            return { items: items, page: query.page, pageSize: query.pageSize, hasMore: true };
          }
          items.push({
            id: result.getString(0),
            categoryId: result.getString(1),
            name: result.getString(2),
            description: result.getString(3),
            priceCents: result.getLong(4),
            imageKey: result.getString(5),
            isActive: result.getLong(6) === 1,
            sortOrder: result.getLong(7),
            updatedAt: result.getLong(8)
          });
        }
        return { items: items, page: query.page, pageSize: query.pageSize, hasMore: false };
      } finally {
        result.close();
      }
    });
  }

  async contains(snapshot: SessionSnapshot, productId: string): Promise<boolean> {
    return this.database.run(async (store: relationalStore.RdbStore): Promise<boolean> => {
      const userId: string = this.userIdFor(snapshot);
      const result: relationalStore.ResultSet = await store.querySql(
        'SELECT 1 FROM favorites WHERE user_id = ? AND product_id = ? LIMIT 1',
        [userId, productId]
      );
      try {
        return result.goToNextRow();
      } finally {
        result.close();
      }
    });
  }

  // undefined means the product does not exist when desired is true.
  async setDesired(snapshot: SessionSnapshot, productId: string, desired: boolean, now: number): Promise<boolean | undefined> {
    return this.database.run(async (database: relationalStore.RdbStore): Promise<boolean | undefined> => {
      const store = await database.createTransaction();
      try {
      const userId: string = this.userIdFor(snapshot);
      if (desired) {
        const product: relationalStore.ResultSet = await store.querySql(
          'SELECT 1 FROM products WHERE id = ? LIMIT 1', [productId]
        );
        let exists: boolean = false;
        try {
          exists = product.goToNextRow();
        } finally {
          product.close();
        }
        if (!exists) {
          await store.commit();
          return undefined;
        }
        await store.execute(
          'INSERT OR IGNORE INTO favorites (user_id, product_id, created_at) VALUES (?, ?, ?)',
          [userId, productId, now]
        );
        // executeSql returns void; confirm that IGNORE did not suppress a different constraint failure.
        const saved: relationalStore.ResultSet = await store.querySql(
          'SELECT 1 FROM favorites WHERE user_id = ? AND product_id = ? LIMIT 1',
          [userId, productId]
        );
        try {
          if (!saved.goToNextRow()) {
            throw new Error('Favorite was not saved');
          }
        } finally {
          saved.close();
        }
        await store.commit();
        return true;
      }
      await store.execute('DELETE FROM favorites WHERE user_id = ? AND product_id = ?', [userId, productId]);
      await store.commit();
      return false;
      } catch (error) {
        await store.rollback();
        throw new Error('Favorite update failed');
      }
    });
  }
}
