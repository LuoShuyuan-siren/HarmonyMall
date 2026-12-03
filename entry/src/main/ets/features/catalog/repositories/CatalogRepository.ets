import { relationalStore } from '@kit.ArkData';
import { Database } from '../../../infrastructure/database/Database';
import { Category, PageResult, Product, ProductQuery, ProductSort } from '../../../models/Models';

const PRODUCT_COLUMNS: string =
  'id,category_id,name,description,price_cents,image_key,is_active,sort_order,updated_at';

export class CatalogRepository {
  private readonly database: Database;

  constructor(database: Database) {
    this.database = database;
  }

  importSeed(categories: Category[], products: Product[]): Promise<void> {
    return this.database.transaction(async (store: relationalStore.RdbStore): Promise<void> => {
      for (const category of categories) {
        await store.executeSql('INSERT OR IGNORE INTO categories (id,name,sort_order) VALUES (?,?,?)',
          [category.id, category.name, category.sortOrder]);
      }
      for (const product of products) {
        await store.executeSql(`INSERT OR IGNORE INTO products (${PRODUCT_COLUMNS}) VALUES (?,?,?,?,?,?,?,?,?)`,
          [product.id, product.categoryId, product.name, product.description, product.priceCents, product.imageKey,
            product.isActive ? 1 : 0, product.sortOrder, product.updatedAt]);
      }
    });
  }

  listCategories(): Promise<Category[]> {
    return this.database.run(async (store: relationalStore.RdbStore): Promise<Category[]> => {
      const cursor = await store.querySql('SELECT id,name,sort_order FROM categories ORDER BY sort_order,id');
      try {
        const categories: Category[] = [];
        while (cursor.goToNextRow()) {
          categories.push({ id: cursor.getString(0), name: cursor.getString(1), sortOrder: cursor.getLong(2) });
        }
        return categories;
      } finally {
        cursor.close();
      }
    });
  }

  listProducts(query: ProductQuery): Promise<PageResult<Product>> {
    const conditions: string[] = ['is_active = 1'];
    const args: relationalStore.ValueType[] = [];
    if (query.categoryId !== undefined) {
      conditions.push('category_id = ?');
      args.push(query.categoryId);
    }
    if (query.keyword) {
      conditions.push('(instr(lower(name), lower(?)) > 0 OR instr(lower(description), lower(?)) > 0)');
      args.push(query.keyword, query.keyword);
    }
    if (query.minPriceCents !== undefined) {
      conditions.push('price_cents >= ?');
      args.push(query.minPriceCents);
    }
    if (query.maxPriceCents !== undefined) {
      conditions.push('price_cents <= ?');
      args.push(query.maxPriceCents);
    }
    let order: string = 'sort_order ASC, id ASC';
    if (query.sort === ProductSort.PRICE_ASC) {
      order = 'price_cents ASC, id ASC';
    } else if (query.sort === ProductSort.PRICE_DESC) {
      order = 'price_cents DESC, id ASC';
    }
    args.push(query.pageSize + 1, (query.page - 1) * query.pageSize);
    const sql = `SELECT ${PRODUCT_COLUMNS} FROM products WHERE ${conditions.join(' AND ')}
      ORDER BY ${order} LIMIT ? OFFSET ?`;
    return this.database.run(async (store: relationalStore.RdbStore): Promise<PageResult<Product>> => {
      const cursor = await store.querySql(sql, args);
      try {
        const items: Product[] = [];
        while (cursor.goToNextRow()) {
          items.push(this.readProduct(cursor));
        }
        const hasMore = items.length > query.pageSize;
        if (hasMore) {
          items.pop();
        }
        return { items, page: query.page, pageSize: query.pageSize, hasMore };
      } finally {
        cursor.close();
      }
    });
  }

  getProduct(id: string): Promise<Product | undefined> {
    return this.database.run(async (store: relationalStore.RdbStore): Promise<Product | undefined> => {
      const cursor = await store.querySql(`SELECT ${PRODUCT_COLUMNS} FROM products WHERE id = ?`, [id]);
      try {
        return cursor.goToNextRow() ? this.readProduct(cursor) : undefined;
      } finally {
        cursor.close();
      }
    });
  }

  private readProduct(cursor: relationalStore.ResultSet): Product {
    return {
      id: cursor.getString(0), categoryId: cursor.getString(1), name: cursor.getString(2),
      description: cursor.getString(3), priceCents: cursor.getLong(4), imageKey: cursor.getString(5),
      isActive: cursor.getLong(6) === 1, sortOrder: cursor.getLong(7), updatedAt: cursor.getLong(8)
    };
  }
}
