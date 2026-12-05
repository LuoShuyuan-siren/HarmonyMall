import { abilityDelegatorRegistry } from '@kit.TestKit';
import { UIAbility } from '@kit.AbilityKit';
import { relationalStore } from '@kit.ArkData';
import { Database } from '../../../main/ets/infrastructure/database/Database';
import { SessionContext } from '../../../main/ets/infrastructure/SessionContext';
import { FavoriteRepository } from '../../../main/ets/features/extras/repositories/FavoriteRepository';
import { FavoriteServiceImpl } from '../../../main/ets/features/extras/services/FavoriteServiceImpl';

export const TEST_USER_A: string = 'a0000000-0000-4000-8000-000000000001';
export const TEST_USER_B: string = 'b0000000-0000-4000-8000-000000000002';
export const TEST_CATEGORY: string = 'c0000000-0000-4000-8000-000000000001';
export const TEST_P1: string = 'f0000000-0000-4000-8000-000000000001';
export const TEST_P2: string = 'f0000000-0000-4000-8000-000000000002';
export const TEST_P3: string = 'f0000000-0000-4000-8000-000000000003';
export const TEST_P4: string = 'f0000000-0000-4000-8000-000000000004';
export const TEST_P5: string = 'f0000000-0000-4000-8000-000000000005';
export const MISSING_PRODUCT: string = 'f0000000-0000-4000-8000-000000000999';

export class FavoriteFixture {
  readonly database: Database = new Database('FavoriteRegression_' + Date.now() + '.db');
  readonly session: SessionContext = new SessionContext(this.database);
  readonly repository: FavoriteRepository = new FavoriteRepository(this.database, this.session);
  readonly service: FavoriteServiceImpl = new FavoriteServiceImpl(this.repository, this.session);
  private initialized: boolean = false;

  async initialize(): Promise<void> {
    const ability: UIAbility = await abilityDelegatorRegistry.getAbilityDelegator().getCurrentTopAbility();
    await this.database.initialize(ability.context);
    this.initialized = true;
    await this.cleanup();
  }

  async prepare(): Promise<void> {
    await this.cleanup();
    try {
      await this.database.transaction(async (store: relationalStore.RdbStore): Promise<void> => {
        await store.executeSql('INSERT INTO categories (id, name, sort_order) VALUES (?, ?, ?)',
          [TEST_CATEGORY, 'Favorite Test Category', 1]);
        await store.executeSql('INSERT INTO users (id, username, display_name, created_at, updated_at) VALUES (?, ?, ?, ?, ?)',
          [TEST_USER_A, 'hm_fav_test_a', 'Test A', 1000, 1000]);
        await store.executeSql('INSERT INTO users (id, username, display_name, created_at, updated_at) VALUES (?, ?, ?, ?, ?)',
          [TEST_USER_B, 'hm_fav_test_b', 'Test B', 1000, 1000]);
        await this.insertProduct(store, TEST_P1, true, 1);
        await this.insertProduct(store, TEST_P2, false, 2);
        await this.insertProduct(store, TEST_P3, true, 3);
        await this.insertProduct(store, TEST_P4, true, 4);
        await this.insertProduct(store, TEST_P5, true, 5);
      });
    } catch (error) {
      await this.cleanup();
      throw new Error('Favorite test fixture preparation failed');
    }
  }

  private async insertProduct(store: relationalStore.RdbStore, id: string, active: boolean, order: number): Promise<void> {
    await store.executeSql('INSERT INTO products (id, category_id, name, description, price_cents, image_key, is_active, sort_order, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
      [id, TEST_CATEGORY, 'Favorite Test Product', 'Test only', 100, 'test_product', active ? 1 : 0, order, 1000]);
  }

  async cleanup(): Promise<void> {
    if (!this.initialized) { return; }
    await this.session.replace();
    await this.database.transaction(async (store: relationalStore.RdbStore): Promise<void> => {
      await store.executeSql('DELETE FROM favorites WHERE user_id IN (?, ?)', [TEST_USER_A, TEST_USER_B]);
      await store.executeSql('DELETE FROM products WHERE id IN (?, ?, ?, ?, ?)',
        [TEST_P1, TEST_P2, TEST_P3, TEST_P4, TEST_P5]);
      await store.executeSql('DELETE FROM users WHERE id IN (?, ?)', [TEST_USER_A, TEST_USER_B]);
      await store.executeSql('DELETE FROM categories WHERE id = ?', [TEST_CATEGORY]);
    });
  }

  private async count(sql: string, args: Array<relationalStore.ValueType>): Promise<number> {
    return this.database.run(async (store: relationalStore.RdbStore): Promise<number> => {
      const result: relationalStore.ResultSet = await store.querySql(sql, args);
      try {
        if (!result.goToNextRow()) { throw new Error('Count query returned no row'); }
        return result.getLong(0);
      } finally { result.close(); }
    });
  }

  async favoriteCount(userId: string, productId: string): Promise<number> {
    return this.count('SELECT COUNT(*) FROM favorites WHERE user_id = ? AND product_id = ?', [userId, productId]);
  }

  async favoriteCreatedAt(userId: string, productId: string): Promise<number> {
    return this.database.run(async (store: relationalStore.RdbStore): Promise<number> => {
      const result: relationalStore.ResultSet = await store.querySql(
        'SELECT created_at FROM favorites WHERE user_id = ? AND product_id = ?', [userId, productId]);
      try {
        if (!result.goToNextRow()) { throw new Error('Favorite missing'); }
        return result.getLong(0);
      } finally { result.close(); }
    });
  }

  async seedPagination(): Promise<void> {
    await this.database.transaction(async (store: relationalStore.RdbStore): Promise<void> => {
      const ids: string[] = [TEST_P1, TEST_P2, TEST_P3, TEST_P4, TEST_P5];
      const times: number[] = [1000, 1000, 900, 800, 700];
      for (let i: number = 0; i < ids.length; i++) {
        await store.executeSql('INSERT INTO favorites (user_id, product_id, created_at) VALUES (?, ?, ?)',
          [TEST_USER_A, ids[i], times[i]]);
      }
    });
  }

  async ownedRowCount(): Promise<number> {
    const favorites: number = await this.count('SELECT COUNT(*) FROM favorites WHERE user_id IN (?, ?)',
      [TEST_USER_A, TEST_USER_B]);
    const products: number = await this.count('SELECT COUNT(*) FROM products WHERE id IN (?, ?, ?, ?, ?)',
      [TEST_P1, TEST_P2, TEST_P3, TEST_P4, TEST_P5]);
    const users: number = await this.count('SELECT COUNT(*) FROM users WHERE id IN (?, ?)',
      [TEST_USER_A, TEST_USER_B]);
    const categories: number = await this.count('SELECT COUNT(*) FROM categories WHERE id = ?', [TEST_CATEGORY]);
    return favorites + products + users + categories;
  }
}
