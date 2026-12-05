import { util } from '@kit.ArkTS';
import { relationalStore } from '@kit.ArkData';
import { lineTotal, MonthRange, requireCents, shanghaiMonthRange } from '../../../common/utils/DomainRules';
import { Database } from '../../../infrastructure/database/Database';
import { SessionContext } from '../../../infrastructure/SessionContext';
import { Address, CartCheckoutSource, CartItem, CartLine, CartView, CategorySpend, CheckoutSource,
  DirectCheckoutSource, MonthlyStats, Order, OrderDetail, OrderItem, OrderQuery, OrderStatus, PageResult,
  Product, QuoteLine } from '../../../models/Models';
import { ErrorCode, Result } from '../../../models/contracts/Result';
import { failure, hasDuplicate, success, validPage, validQuantity } from '../services/ShoppingSupport';

const QUOTE_TTL_MS: number = 5 * 60 * 1000;

class ProductRecord {
  id: string = '';
  categoryId: string = '';
  categoryName: string = '';
  name: string = '';
  description: string = '';
  priceCents: number = 0;
  imageKey: string = '';
  isActive: boolean = false;
  sortOrder: number = 0;
  updatedAt: number = 0;
}

class CartRecord {
  id: string = '';
  userId: string = '';
  productId: string = '';
  quantity: number = 0;
  selected: boolean = false;
  createdAt: number = 0;
  updatedAt: number = 0;
}

export class StoredQuote {
  quoteId: string = '';
  userId: string = '';
  generation: number = 0;
  expiresAt: number = 0;
  totalCents: number = 0;
  kind: string = '';
  address: Address = {
    id: '', userId: '', recipient: '', phone: '', region: '', detail: '', isDefault: false, createdAt: 0, updatedAt: 0
  };
  lines: QuoteLine[] = [];
}

class SqlCursor {
  private result: relationalStore.ResultSet;
  constructor(result: relationalStore.ResultSet) {
    this.result = result;
  }
  text(name: string): string {
    return this.result.getString(this.result.getColumnIndex(name));
  }
  long(name: string): number {
    return this.result.getLong(this.result.getColumnIndex(name));
  }
  flag(name: string): boolean {
    return this.long(name) === 1;
  }
  optionalLong(name: string): number | undefined {
    const index = this.result.getColumnIndex(name);
    if (this.result.isColumnNull(index)) {
      return undefined;
    }
    return this.result.getLong(index);
  }
}

export class ShoppingRepository {
  private database: Database;
  private session: SessionContext;

  constructor(database: Database, session: SessionContext) {
    this.database = database;
    this.session = session;
  }

  async withSession<T>(work: (userId: string, generation: number, store: relationalStore.Transaction) => Promise<Result<T>>): Promise<Result<T>> {
    const before = this.session.current();
    if (before.userId === undefined || before.userId.length === 0) {
      return failure<T>(ErrorCode.UNAUTHENTICATED, '请先登录后再继续', false);
    }
    const userId = before.userId;
    const generation = before.generation;
    try {
      const result = await this.database.run(async (database: relationalStore.RdbStore): Promise<Result<T>> => {
        if (!this.stillCurrent(userId, generation)) {
          return failure<T>(ErrorCode.SESSION_CHANGED, '登录状态已变化，请重试', true);
        }
        const store = await database.createTransaction();
        try {
          const value = await work(userId, generation, store);
          if (value.ok) {
            await store.commit();
          } else {
            await store.rollback();
          }
          return value;
        } catch (inner) {
          await store.rollback();
          throw new Error('Database operation failed');
        }
      });
      if (!this.stillCurrent(userId, generation)) {
        return failure<T>(ErrorCode.SESSION_CHANGED, '登录状态已变化，请重试', true);
      }
      return result;
    } catch (error) {
      return failure<T>(ErrorCode.STORAGE_ERROR, '本地数据暂时不可用，请重试', true);
    }
  }

  getCart(): Promise<Result<CartView>> {
    return this.withSession(async (userId: string, generation: number, store: relationalStore.Transaction): Promise<Result<CartView>> => {
      if (!this.stillCurrent(userId, generation)) {
        return failure<CartView>(ErrorCode.SESSION_CHANGED, '登录状态已变化，请重试', true);
      }
      return this.readCart(store, userId);
    });
  }

  add(productId: string, quantity: number): Promise<Result<CartView>> {
    if (productId.length === 0 || !validQuantity(quantity)) {
      return Promise.resolve(failure<CartView>(ErrorCode.VALIDATION_ERROR, '请选择商品，数量需在 1 到 99 之间', false));
    }
    return this.withSession(async (userId: string, generation: number, store: relationalStore.Transaction): Promise<Result<CartView>> => {
      if (!this.stillCurrent(userId, generation)) {
        return failure<CartView>(ErrorCode.SESSION_CHANGED, '登录状态已变化，请重试', true);
      }
      const product = await this.findProduct(store, productId);
      if (product === undefined) {
        return failure<CartView>(ErrorCode.NOT_FOUND, '没有找到该商品', false);
      }
      if (!product.isActive) {
        return failure<CartView>(ErrorCode.PRODUCT_UNAVAILABLE, '商品已下架，暂时不能购买', false);
      }
      const existing = await this.findCartByProduct(store, userId, productId);
      const now = Date.now();
      if (existing === undefined) {
        const args: Array<relationalStore.ValueType> = [util.generateRandomUUID(), userId, productId, quantity, 1, now, now];
        await store.execute('INSERT INTO cart_items (id, user_id, product_id, quantity, selected, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?)', args);
      } else {
        const next = existing.quantity + quantity;
        if (!validQuantity(next)) {
          return failure<CartView>(ErrorCode.VALIDATION_ERROR, '购物车中该商品数量不能超过 99', false);
        }
        const args: Array<relationalStore.ValueType> = [next, now, existing.id, userId];
        await store.execute('UPDATE cart_items SET quantity = ?, updated_at = ? WHERE id = ? AND user_id = ?', args);
        if (await this.changes(store) !== 1) {
          return failure<CartView>(ErrorCode.STORAGE_ERROR, '本地数据暂时不可用，请重试', true);
        }
      }
      return this.readCart(store, userId);
    });
  }

  setQuantity(itemId: string, quantity: number): Promise<Result<CartView>> {
    if (itemId.length === 0 || !validQuantity(quantity)) {
      return Promise.resolve(failure<CartView>(ErrorCode.VALIDATION_ERROR, '数量需在 1 到 99 之间', false));
    }
    return this.withSession(async (userId: string, generation: number, store: relationalStore.Transaction): Promise<Result<CartView>> => {
      if (!this.stillCurrent(userId, generation)) {
        return failure<CartView>(ErrorCode.SESSION_CHANGED, '登录状态已变化，请重试', true);
      }
      const existing = await this.findCartById(store, userId, itemId);
      if (existing === undefined) {
        return failure<CartView>(ErrorCode.NOT_FOUND, '没有找到对应的购物车商品', false);
      }
      const args: Array<relationalStore.ValueType> = [quantity, Date.now(), itemId, userId];
      await store.execute('UPDATE cart_items SET quantity = ?, updated_at = ? WHERE id = ? AND user_id = ?', args);
      if (await this.changes(store) !== 1) {
        return failure<CartView>(ErrorCode.STORAGE_ERROR, '本地数据暂时不可用，请重试', true);
      }
      return this.readCart(store, userId);
    });
  }

  setSelected(itemIds: string[], selected: boolean): Promise<Result<CartView>> {
    if (itemIds.length === 0 || hasDuplicate(itemIds)) {
      return Promise.resolve(failure<CartView>(ErrorCode.VALIDATION_ERROR, '请选择要更新的购物车商品', false));
    }
    return this.withSession(async (userId: string, generation: number, store: relationalStore.Transaction): Promise<Result<CartView>> => {
      if (!this.stillCurrent(userId, generation)) {
        return failure<CartView>(ErrorCode.SESSION_CHANGED, '登录状态已变化，请重试', true);
      }
      for (let index = 0; index < itemIds.length; index++) {
        const existing = await this.findCartById(store, userId, itemIds[index]);
        if (existing === undefined) {
          return failure<CartView>(ErrorCode.NOT_FOUND, '没有找到对应的购物车商品', false);
        }
      }
      const selectedValue = selected ? 1 : 0;
      const now = Date.now();
      for (let index = 0; index < itemIds.length; index++) {
        const args: Array<relationalStore.ValueType> = [selectedValue, now, itemIds[index], userId];
        await store.execute('UPDATE cart_items SET selected = ?, updated_at = ? WHERE id = ? AND user_id = ?', args);
        if (await this.changes(store) !== 1) {
          return failure<CartView>(ErrorCode.STORAGE_ERROR, '本地数据暂时不可用，请重试', true);
        }
      }
      return this.readCart(store, userId);
    });
  }

  remove(itemIds: string[]): Promise<Result<CartView>> {
    if (itemIds.length === 0 || hasDuplicate(itemIds)) {
      return Promise.resolve(failure<CartView>(ErrorCode.VALIDATION_ERROR, '请选择要删除的购物车商品', false));
    }
    return this.withSession(async (userId: string, generation: number, store: relationalStore.Transaction): Promise<Result<CartView>> => {
      if (!this.stillCurrent(userId, generation)) {
        return failure<CartView>(ErrorCode.SESSION_CHANGED, '登录状态已变化，请重试', true);
      }
      for (let index = 0; index < itemIds.length; index++) {
        const existing = await this.findCartById(store, userId, itemIds[index]);
        if (existing === undefined) {
          return failure<CartView>(ErrorCode.NOT_FOUND, '没有找到对应的购物车商品', false);
        }
      }
      for (let index = 0; index < itemIds.length; index++) {
        const args: Array<relationalStore.ValueType> = [itemIds[index], userId];
        await store.execute('DELETE FROM cart_items WHERE id = ? AND user_id = ?', args);
        if (await this.changes(store) !== 1) {
          return failure<CartView>(ErrorCode.STORAGE_ERROR, '本地数据暂时不可用，请重试', true);
        }
      }
      return this.readCart(store, userId);
    });
  }

  listAddresses(): Promise<Result<Address[]>> {
    return this.withSession(async (userId: string, generation: number, store: relationalStore.Transaction): Promise<Result<Address[]>> => {
      if (!this.stillCurrent(userId, generation)) {
        return failure<Address[]>(ErrorCode.SESSION_CHANGED, '登录状态已变化，请重试', true);
      }
      return success(await this.readAddresses(store, userId));
    });
  }

  prepareQuote(store: relationalStore.Transaction, userId: string, generation: number, source: CheckoutSource,
    addressId: string, now: number): Promise<Result<StoredQuote>> {
    return this.prepareQuoteInner(store, userId, generation, source, addressId, now);
  }

  async findOrderByRequest(store: relationalStore.Transaction, userId: string, requestId: string): Promise<Order | undefined> {
    const sql = 'SELECT id, user_id, status, total_cents, recipient_snapshot, phone_snapshot, region_snapshot, detail_snapshot, client_request_id, created_at, paid_at, cancelled_at FROM orders WHERE user_id = ? AND client_request_id = ?';
    const args: Array<relationalStore.ValueType> = [userId, requestId];
    return this.readSingleOrder(store, sql, args);
  }

  readOrderDetail(store: relationalStore.Transaction, userId: string, orderId: string): Promise<Result<OrderDetail>> {
    return this.readOrderDetailInner(store, userId, orderId);
  }

  async markPaid(store: relationalStore.Transaction, userId: string, orderId: string, paidAt: number): Promise<Result<OrderDetail>> {
    const args: Array<relationalStore.ValueType> = [OrderStatus.PAID, paidAt, orderId, userId, OrderStatus.PENDING_PAYMENT];
    await store.execute('UPDATE orders SET status = ?, paid_at = ? WHERE id = ? AND user_id = ? AND status = ?', args);
    if (await this.changes(store) !== 1) {
      return failure<OrderDetail>(ErrorCode.INVALID_ORDER_STATE, '订单状态已变化，请刷新后重试', false);
    }
    return this.readOrderDetailInner(store, userId, orderId);
  }

  async markCancelled(store: relationalStore.Transaction, userId: string, orderId: string, cancelledAt: number): Promise<Result<OrderDetail>> {
    const args: Array<relationalStore.ValueType> = [OrderStatus.CANCELLED, cancelledAt, orderId, userId, OrderStatus.PENDING_PAYMENT];
    await store.execute('UPDATE orders SET status = ?, cancelled_at = ? WHERE id = ? AND user_id = ? AND status = ?', args);
    if (await this.changes(store) !== 1) {
      return failure<OrderDetail>(ErrorCode.INVALID_ORDER_STATE, '订单状态已变化，请刷新后重试', false);
    }
    return this.readOrderDetailInner(store, userId, orderId);
  }

  findOrder(store: relationalStore.Transaction, userId: string, orderId: string): Promise<Order | undefined> {
    const sql = 'SELECT id, user_id, status, total_cents, recipient_snapshot, phone_snapshot, region_snapshot, detail_snapshot, client_request_id, created_at, paid_at, cancelled_at FROM orders WHERE id = ? AND user_id = ?';
    const args: Array<relationalStore.ValueType> = [orderId, userId];
    return this.readSingleOrder(store, sql, args);
  }

  listOrders(query: OrderQuery): Promise<Result<PageResult<Order>>> {
    if (!validPage(query.page, query.pageSize)) {
      return Promise.resolve(failure<PageResult<Order>>(ErrorCode.VALIDATION_ERROR, '分页参数无效', false));
    }
    return this.withSession(async (userId: string, generation: number, store: relationalStore.Transaction): Promise<Result<PageResult<Order>>> => {
      if (!this.stillCurrent(userId, generation)) {
        return failure<PageResult<Order>>(ErrorCode.SESSION_CHANGED, '登录状态已变化，请重试', true);
      }
      const offset = (query.page - 1) * query.pageSize;
      const limit = query.pageSize + 1;
      let sql = 'SELECT id, user_id, status, total_cents, recipient_snapshot, phone_snapshot, region_snapshot, detail_snapshot, client_request_id, created_at, paid_at, cancelled_at FROM orders WHERE user_id = ?';
      const args: Array<relationalStore.ValueType> = [userId];
      if (query.status !== undefined) {
        sql = sql + ' AND status = ?';
        args.push(query.status);
      }
      sql = sql + ' ORDER BY created_at DESC, id DESC LIMIT ? OFFSET ?';
      args.push(limit);
      args.push(offset);
      const rows = await this.readOrders(store, sql, args);
      const items: Order[] = [];
      let hasMore = false;
      for (let index = 0; index < rows.length; index++) {
        if (items.length === query.pageSize) {
          hasMore = true;
          break;
        }
        items.push(rows[index]);
      }
      const page: PageResult<Order> = { items: items, page: query.page, pageSize: query.pageSize, hasMore: hasMore };
      return success(page);
    });
  }

  getMonthlySpend(month: string): Promise<Result<MonthlyStats>> {
    let range: MonthRange;
    try {
      range = shanghaiMonthRange(month);
    } catch (error) {
      return Promise.resolve(failure<MonthlyStats>(ErrorCode.VALIDATION_ERROR, '月份格式应为 YYYY-MM', false));
    }
    return this.withSession(async (userId: string, generation: number, store: relationalStore.Transaction): Promise<Result<MonthlyStats>> => {
      if (!this.stillCurrent(userId, generation)) {
        return failure<MonthlyStats>(ErrorCode.SESSION_CHANGED, '登录状态已变化，请重试', true);
      }
      const totalSql = 'SELECT COUNT(*), COALESCE(SUM(COALESCE((SELECT paid_cents FROM payments WHERE order_id=orders.id),total_cents)-COALESCE((SELECT SUM(r.amount_cents) FROM refunds r JOIN order_items ri ON ri.id=r.item_id WHERE ri.order_id=orders.id AND r.status=\'SUCCESS\'),0)), 0) FROM orders WHERE user_id = ? AND status = ? AND paid_at >= ? AND paid_at < ?';
      const totalArgs: Array<relationalStore.ValueType> = [userId, OrderStatus.PAID, range.start, range.end];
      const totalCursor = await store.querySql(totalSql, totalArgs);
      let paidOrderCount = 0;
      let totalCents = 0;
      try {
        if (!totalCursor.goToNextRow()) {
          throw new Error('Missing spend total');
        }
        paidOrderCount = totalCursor.getLong(0);
        totalCents = requireCents(totalCursor.getLong(1));
      } finally {
        totalCursor.close();
      }
      const categorySql = 'SELECT oi.category_id_snapshot, oi.category_name_snapshot, SUM(COALESCE((SELECT paid_cents FROM payment_items WHERE item_id=oi.id),oi.line_total_cents)-COALESCE((SELECT amount_cents FROM refunds WHERE item_id=oi.id AND status=\'SUCCESS\'),0)) AS amount_cents FROM orders o JOIN order_items oi ON oi.order_id = o.id WHERE o.user_id = ? AND o.status = ? AND o.paid_at >= ? AND o.paid_at < ? GROUP BY oi.category_id_snapshot, oi.category_name_snapshot';
      const categoryCursor = await store.querySql(categorySql, totalArgs);
      const categories: CategorySpend[] = [];
      let categorySum = 0;
      try {
        while (categoryCursor.goToNextRow()) {
          const cursor = new SqlCursor(categoryCursor);
          const amount = requireCents(cursor.long('amount_cents'));
          categorySum = requireCents(categorySum + amount);
          const spend: CategorySpend = {
            categoryId: cursor.text('category_id_snapshot'),
            categoryName: cursor.text('category_name_snapshot'),
            amountCents: amount
          };
          categories.push(spend);
        }
      } finally {
        categoryCursor.close();
      }
      if (categorySum !== totalCents) {
        return failure<MonthlyStats>(ErrorCode.STORAGE_ERROR, '本地数据暂时不可用，请重试', true);
      }
      this.sortCategories(categories);
      const stats: MonthlyStats = {
        month: month, totalCents: totalCents, paidOrderCount: paidOrderCount, categories: categories
      };
      return success(stats);
    });
  }

  private stillCurrent(userId: string, generation: number): boolean {
    return this.session.isCurrent({ userId: userId, generation: generation });
  }

  private async prepareQuoteInner(store: relationalStore.Transaction, userId: string, generation: number,
    source: CheckoutSource, addressId: string, now: number): Promise<Result<StoredQuote>> {
    if (addressId.length === 0) {
      return failure<StoredQuote>(ErrorCode.VALIDATION_ERROR, '请选择收货地址', false);
    }
    const address = await this.findAddress(store, userId, addressId);
    if (address === undefined) {
      return failure<StoredQuote>(ErrorCode.NOT_FOUND, '没有找到收货地址', false);
    }
    const lines: QuoteLine[] = [];
    let total = 0;
    let kind = '';
    if (source.kind === 'CART') {
      const cartSource = source as CartCheckoutSource;
      kind = 'CART';
      if (cartSource.cartItemIds.length === 0 || hasDuplicate(cartSource.cartItemIds)) {
        return failure<StoredQuote>(ErrorCode.VALIDATION_ERROR, '请选择要结算的商品', false);
      }
      for (let index = 0; index < cartSource.cartItemIds.length; index++) {
        const cart = await this.findCartById(store, userId, cartSource.cartItemIds[index]);
        if (cart === undefined) {
          return failure<StoredQuote>(ErrorCode.NOT_FOUND, '没有找到对应的购物车商品', false);
        }
        const built = await this.quoteLine(store, cart.productId, cart.quantity, cart.id);
        if (built.ok === false) {
          return failure<StoredQuote>(built.code, built.message, built.retryable);
        }
        try {
          total = this.addCents(total, built.value.lineTotalCents);
        } catch (error) {
          return failure<StoredQuote>(ErrorCode.VALIDATION_ERROR, '商品金额无效', false);
        }
        lines.push(built.value);
      }
    } else {
      const directSource = source as DirectCheckoutSource;
      kind = 'DIRECT';
      if (directSource.productId.length === 0 || !validQuantity(directSource.quantity)) {
        return failure<StoredQuote>(ErrorCode.VALIDATION_ERROR, '购买数量需在 1 到 99 之间', false);
      }
      const built = await this.quoteLine(store, directSource.productId, directSource.quantity, '');
      if (built.ok === false) {
        return failure<StoredQuote>(built.code, built.message, built.retryable);
      }
      total = built.value.lineTotalCents;
      lines.push(built.value);
    }
    const stored = new StoredQuote();
    stored.quoteId = util.generateRandomUUID();
    stored.userId = userId;
    stored.generation = generation;
    stored.expiresAt = now + QUOTE_TTL_MS;
    stored.totalCents = total;
    stored.kind = kind;
    stored.address = address;
    stored.lines = lines;
    return success(stored);
  }

  private async quoteLine(store: relationalStore.Transaction, productId: string, quantity: number,
    cartItemId: string): Promise<Result<QuoteLine>> {
    const product = await this.findProduct(store, productId);
    if (product === undefined) {
      return failure<QuoteLine>(ErrorCode.NOT_FOUND, '没有找到该商品', false);
    }
    if (!product.isActive) {
      return failure<QuoteLine>(ErrorCode.PRODUCT_UNAVAILABLE, '商品已下架，暂时不能购买', false);
    }
    let amount = 0;
    try {
      amount = lineTotal(product.priceCents, quantity);
    } catch (error) {
      return failure<QuoteLine>(ErrorCode.VALIDATION_ERROR, '商品金额无效', false);
    }
    const line: QuoteLine = {
      productId: product.id,
      quantity: quantity,
      name: product.name,
      categoryId: product.categoryId,
      categoryName: product.categoryName,
      imageKey: product.imageKey,
      unitPriceCents: product.priceCents,
      lineTotalCents: amount
    };
    if (cartItemId.length > 0) {
      line.cartItemId = cartItemId;
    }
    return success(line);
  }

  async insertOrderFromQuote(store: relationalStore.Transaction, userId: string, quote: StoredQuote, requestId: string,
    now: number): Promise<Result<OrderDetail>> {
    const address = await this.findAddress(store, userId, quote.address.id);
    if (address === undefined) {
      return failure<OrderDetail>(ErrorCode.NOT_FOUND, '没有找到收货地址', false);
    }
    if (address.recipient !== quote.address.recipient || address.phone !== quote.address.phone ||
      address.region !== quote.address.region || address.detail !== quote.address.detail) {
      return failure<OrderDetail>(ErrorCode.QUOTE_EXPIRED, '收货信息已变化，请重新确认订单', false);
    }
    const items: OrderItem[] = [];
    let total = 0;
    const orderId = util.generateRandomUUID();
    for (let index = 0; index < quote.lines.length; index++) {
      const line = quote.lines[index];
      const product = await this.findProduct(store, line.productId);
      if (product === undefined) {
        return failure<OrderDetail>(ErrorCode.NOT_FOUND, '没有找到该商品', false);
      }
      if (!product.isActive) {
        return failure<OrderDetail>(ErrorCode.PRODUCT_UNAVAILABLE, '商品已下架，暂时不能购买', false);
      }
      if (product.priceCents !== line.unitPriceCents || product.name !== line.name || product.categoryId !== line.categoryId ||
        product.categoryName !== line.categoryName || product.imageKey !== line.imageKey) {
        return failure<OrderDetail>(ErrorCode.PRICE_CHANGED, '商品信息已变化，请重新确认订单', false);
      }
      if (quote.kind === 'CART') {
        const cartItemId = line.cartItemId;
        if (cartItemId === undefined || cartItemId.length === 0) {
          return failure<OrderDetail>(ErrorCode.STORAGE_ERROR, '本地数据暂时不可用，请重试', true);
        }
        const cart = await this.findCartById(store, userId, cartItemId);
        if (cart === undefined || cart.productId !== line.productId || cart.quantity !== line.quantity) {
          return failure<OrderDetail>(ErrorCode.CART_CHANGED, '购物车已变化，请重新确认订单', false);
        }
      }
      let lineCents = 0;
      try {
        lineCents = lineTotal(line.unitPriceCents, line.quantity);
        total = requireCents(total + lineCents);
      } catch (error) {
        return failure<OrderDetail>(ErrorCode.VALIDATION_ERROR, '订单金额无效，请重新确认', false);
      }
      if (lineCents !== line.lineTotalCents) {
        return failure<OrderDetail>(ErrorCode.PRICE_CHANGED, '商品信息已变化，请重新确认订单', false);
      }
      const item: OrderItem = {
        id: util.generateRandomUUID(),
        orderId: orderId,
        productId: line.productId,
        productNameSnapshot: line.name,
        categoryIdSnapshot: line.categoryId,
        categoryNameSnapshot: line.categoryName,
        imageKeySnapshot: line.imageKey,
        unitPriceCents: line.unitPriceCents,
        quantity: line.quantity,
        lineTotalCents: lineCents
      };
      items.push(item);
    }
    if (items.length === 0 || total !== quote.totalCents) {
      return failure<OrderDetail>(ErrorCode.PRICE_CHANGED, '商品信息已变化，请重新确认订单', false);
    }
    const orderArgs: Array<relationalStore.ValueType> = [
      orderId, userId, OrderStatus.PENDING_PAYMENT, total, quote.address.recipient, quote.address.phone,
      quote.address.region, quote.address.detail, requestId, now
    ];
    await store.execute('INSERT INTO orders (id, user_id, status, total_cents, recipient_snapshot, phone_snapshot, region_snapshot, detail_snapshot, client_request_id, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)', orderArgs);
    for (let index = 0; index < items.length; index++) {
      const item = items[index];
      const itemArgs: Array<relationalStore.ValueType> = [
        item.id, item.orderId, item.productId, item.productNameSnapshot, item.categoryIdSnapshot,
        item.categoryNameSnapshot, item.imageKeySnapshot, item.unitPriceCents, item.quantity, item.lineTotalCents
      ];
      await store.execute('INSERT INTO order_items (id, order_id, product_id, product_name_snapshot, category_id_snapshot, category_name_snapshot, image_key_snapshot, unit_price_cents, quantity, line_total_cents) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)', itemArgs);
    }
    if (quote.kind === 'CART') {
      for (let index = 0; index < quote.lines.length; index++) {
        const line = quote.lines[index];
        const cartItemId = line.cartItemId === undefined ? '' : line.cartItemId;
        const deleteArgs: Array<relationalStore.ValueType> = [cartItemId, userId, line.productId, line.quantity];
        const predicates = new relationalStore.RdbPredicates('cart_items');
        predicates.equalTo('id', cartItemId).equalTo('user_id', userId)
          .equalTo('product_id', line.productId).equalTo('quantity', line.quantity);
        const removed = await store.delete(predicates);
        if (removed !== 1) {
          return failure<OrderDetail>(ErrorCode.CART_CHANGED, '购物车已变化，请重新确认订单', false);
        }
      }
    }
    return this.readOrderDetailInner(store, userId, orderId);
  }

  private addCents(left: number, right: number): number {
    return requireCents(left + right);
  }

  private async readCart(store: relationalStore.Transaction, userId: string): Promise<Result<CartView>> {
    const sql = 'SELECT ci.id AS item_id, ci.user_id, ci.product_id, ci.quantity, ci.selected, ci.created_at, ci.updated_at, p.category_id, p.name, p.description, p.price_cents, p.image_key, p.is_active, p.sort_order, p.updated_at AS product_updated_at FROM cart_items ci JOIN products p ON p.id = ci.product_id WHERE ci.user_id = ? ORDER BY ci.created_at ASC, ci.id ASC';
    const args: Array<relationalStore.ValueType> = [userId];
    const result = await store.querySql(sql, args);
    const lines: CartLine[] = [];
    let storageFailed = false;
    try {
      while (result.goToNextRow()) {
        const cursor = new SqlCursor(result);
        const quantity = cursor.long('quantity');
        const price = cursor.long('price_cents');
        if (!validQuantity(quantity)) {
          storageFailed = true;
          break;
        }
        try {
          const safePrice = requireCents(price);
          lineTotal(safePrice, quantity);
          const item: CartItem = {
            id: cursor.text('item_id'),
            userId: cursor.text('user_id'),
            productId: cursor.text('product_id'),
            quantity: quantity,
            selected: cursor.flag('selected'),
            createdAt: cursor.long('created_at'),
            updatedAt: cursor.long('updated_at')
          };
          const product: Product = {
            id: item.productId,
            categoryId: cursor.text('category_id'),
            name: cursor.text('name'),
            description: cursor.text('description'),
            priceCents: safePrice,
            imageKey: cursor.text('image_key'),
            isActive: cursor.flag('is_active'),
            sortOrder: cursor.long('sort_order'),
            updatedAt: cursor.long('product_updated_at')
          };
          const line: CartLine = { item: item, product: product, available: product.isActive };
          lines.push(line);
        } catch (error) {
          storageFailed = true;
          break;
        }
      }
    } finally {
      result.close();
    }
    if (storageFailed) {
      return failure<CartView>(ErrorCode.STORAGE_ERROR, '本地数据暂时不可用，请重试', true);
    }
    let selectedTotal = 0;
    let selectedQuantity = 0;
    try {
      for (let index = 0; index < lines.length; index++) {
        const line = lines[index];
        if (line.item.selected && line.available) {
          selectedTotal = requireCents(selectedTotal + lineTotal(line.product.priceCents, line.item.quantity));
          selectedQuantity = selectedQuantity + line.item.quantity;
        }
      }
    } catch (error) {
      return failure<CartView>(ErrorCode.STORAGE_ERROR, '本地数据暂时不可用，请重试', true);
    }
    const view: CartView = { items: lines, selectedTotalCents: selectedTotal, selectedQuantity: selectedQuantity };
    return success(view);
  }

  private async findProduct(store: relationalStore.Transaction, productId: string): Promise<ProductRecord | undefined> {
    const sql = 'SELECT p.id, p.category_id, c.name AS category_name, p.name, p.description, p.price_cents, p.image_key, p.is_active, p.sort_order, p.updated_at FROM products p JOIN categories c ON c.id = p.category_id WHERE p.id = ?';
    const args: Array<relationalStore.ValueType> = [productId];
    const result = await store.querySql(sql, args);
    try {
      if (!result.goToNextRow()) {
        return undefined;
      }
      const cursor = new SqlCursor(result);
      const record = new ProductRecord();
      record.id = cursor.text('id');
      record.categoryId = cursor.text('category_id');
      record.categoryName = cursor.text('category_name');
      record.name = cursor.text('name');
      record.description = cursor.text('description');
      record.priceCents = requireCents(cursor.long('price_cents'));
      record.imageKey = cursor.text('image_key');
      record.isActive = cursor.flag('is_active');
      record.sortOrder = cursor.long('sort_order');
      record.updatedAt = cursor.long('updated_at');
      return record;
    } finally {
      result.close();
    }
  }

  private async findCartByProduct(store: relationalStore.Transaction, userId: string, productId: string): Promise<CartRecord | undefined> {
    const sql = 'SELECT id, user_id, product_id, quantity, selected, created_at, updated_at FROM cart_items WHERE user_id = ? AND product_id = ?';
    const args: Array<relationalStore.ValueType> = [userId, productId];
    return this.readCartRecord(store, sql, args);
  }

  private async findCartById(store: relationalStore.Transaction, userId: string, itemId: string): Promise<CartRecord | undefined> {
    const sql = 'SELECT id, user_id, product_id, quantity, selected, created_at, updated_at FROM cart_items WHERE id = ? AND user_id = ?';
    const args: Array<relationalStore.ValueType> = [itemId, userId];
    return this.readCartRecord(store, sql, args);
  }

  private async readCartRecord(store: relationalStore.Transaction, sql: string, args: Array<relationalStore.ValueType>): Promise<CartRecord | undefined> {
    const result = await store.querySql(sql, args);
    try {
      if (!result.goToNextRow()) {
        return undefined;
      }
      const cursor = new SqlCursor(result);
      const record = new CartRecord();
      record.id = cursor.text('id');
      record.userId = cursor.text('user_id');
      record.productId = cursor.text('product_id');
      record.quantity = cursor.long('quantity');
      record.selected = cursor.flag('selected');
      record.createdAt = cursor.long('created_at');
      record.updatedAt = cursor.long('updated_at');
      return record;
    } finally {
      result.close();
    }
  }

  private async findAddress(store: relationalStore.Transaction, userId: string, addressId: string): Promise<Address | undefined> {
    const sql = 'SELECT id, user_id, recipient, phone, region, detail, is_default, created_at, updated_at FROM addresses WHERE id = ? AND user_id = ?';
    const args: Array<relationalStore.ValueType> = [addressId, userId];
    const result = await store.querySql(sql, args);
    try {
      if (!result.goToNextRow()) {
        return undefined;
      }
      return this.addressFrom(new SqlCursor(result));
    } finally {
      result.close();
    }
  }

  private async readAddresses(store: relationalStore.Transaction, userId: string): Promise<Address[]> {
    const sql = 'SELECT id, user_id, recipient, phone, region, detail, is_default, created_at, updated_at FROM addresses WHERE user_id = ? ORDER BY is_default DESC, created_at ASC, id ASC';
    const args: Array<relationalStore.ValueType> = [userId];
    const result = await store.querySql(sql, args);
    const addresses: Address[] = [];
    try {
      while (result.goToNextRow()) {
        addresses.push(this.addressFrom(new SqlCursor(result)));
      }
    } finally {
      result.close();
    }
    return addresses;
  }

  private addressFrom(cursor: SqlCursor): Address {
    const address: Address = {
      id: cursor.text('id'),
      userId: cursor.text('user_id'),
      recipient: cursor.text('recipient'),
      phone: cursor.text('phone'),
      region: cursor.text('region'),
      detail: cursor.text('detail'),
      isDefault: cursor.flag('is_default'),
      createdAt: cursor.long('created_at'),
      updatedAt: cursor.long('updated_at')
    };
    return address;
  }

  private async readSingleOrder(store: relationalStore.Transaction, sql: string, args: Array<relationalStore.ValueType>): Promise<Order | undefined> {
    const rows = await this.readOrders(store, sql, args);
    if (rows.length === 0) {
      return undefined;
    }
    return rows[0];
  }

  private async readOrders(store: relationalStore.Transaction, sql: string, args: Array<relationalStore.ValueType>): Promise<Order[]> {
    const result = await store.querySql(sql, args);
    const orders: Order[] = [];
    try {
      while (result.goToNextRow()) {
        orders.push(this.orderFrom(new SqlCursor(result)));
      }
    } finally {
      result.close();
    }
    return orders;
  }

  private orderFrom(cursor: SqlCursor): Order {
    const order: Order = {
      id: cursor.text('id'),
      userId: cursor.text('user_id'),
      status: this.statusOf(cursor.text('status')),
      totalCents: requireCents(cursor.long('total_cents')),
      recipientSnapshot: cursor.text('recipient_snapshot'),
      phoneSnapshot: cursor.text('phone_snapshot'),
      regionSnapshot: cursor.text('region_snapshot'),
      detailSnapshot: cursor.text('detail_snapshot'),
      clientRequestId: cursor.text('client_request_id'),
      createdAt: cursor.long('created_at')
    };
    const paidAt = cursor.optionalLong('paid_at');
    if (paidAt !== undefined) {
      order.paidAt = paidAt;
    }
    const cancelledAt = cursor.optionalLong('cancelled_at');
    if (cancelledAt !== undefined) {
      order.cancelledAt = cancelledAt;
    }
    return order;
  }

  private statusOf(value: string): OrderStatus {
    if (value === OrderStatus.PAID) {
      return OrderStatus.PAID;
    }
    if (value === OrderStatus.CANCELLED) {
      return OrderStatus.CANCELLED;
    }
    if (value === OrderStatus.PENDING_PAYMENT) {
      return OrderStatus.PENDING_PAYMENT;
    }
    throw new Error('Invalid order status');
  }

  private async readOrderDetailInner(store: relationalStore.Transaction, userId: string, orderId: string): Promise<Result<OrderDetail>> {
    const order = await this.findOrder(store, userId, orderId);
    if (order === undefined) {
      return failure<OrderDetail>(ErrorCode.NOT_FOUND, '没有找到订单', false);
    }
    const sql = 'SELECT id, order_id, product_id, product_name_snapshot, category_id_snapshot, category_name_snapshot, image_key_snapshot, unit_price_cents, quantity, line_total_cents FROM order_items WHERE order_id = ? ORDER BY id ASC';
    const args: Array<relationalStore.ValueType> = [orderId];
    const result = await store.querySql(sql, args);
    const items: OrderItem[] = [];
    try {
      while (result.goToNextRow()) {
        const cursor = new SqlCursor(result);
        const item: OrderItem = {
          id: cursor.text('id'),
          orderId: cursor.text('order_id'),
          productId: cursor.text('product_id'),
          productNameSnapshot: cursor.text('product_name_snapshot'),
          categoryIdSnapshot: cursor.text('category_id_snapshot'),
          categoryNameSnapshot: cursor.text('category_name_snapshot'),
          imageKeySnapshot: cursor.text('image_key_snapshot'),
          unitPriceCents: requireCents(cursor.long('unit_price_cents')),
          quantity: cursor.long('quantity'),
          lineTotalCents: requireCents(cursor.long('line_total_cents'))
        };
        items.push(item);
      }
    } finally {
      result.close();
    }
    let sum = 0;
    try {
      if (items.length === 0) {
        throw new Error('Order has no items');
      }
      for (let index = 0; index < items.length; index++) {
        const item = items[index];
        if (lineTotal(item.unitPriceCents, item.quantity) !== item.lineTotalCents) {
          throw new Error('Line total mismatch');
        }
        sum = requireCents(sum + item.lineTotalCents);
      }
    } catch (error) {
      return failure<OrderDetail>(ErrorCode.STORAGE_ERROR, '本地数据暂时不可用，请重试', true);
    }
    if (sum !== order.totalCents) {
      return failure<OrderDetail>(ErrorCode.STORAGE_ERROR, '本地数据暂时不可用，请重试', true);
    }
    const detail: OrderDetail = { order: order, items: items };
    return success(detail);
  }

  private async changes(store: relationalStore.Transaction): Promise<number> {
    const result = await store.querySql('SELECT changes()', []);
    try {
      if (!result.goToNextRow()) {
        throw new Error('Missing changes');
      }
      return result.getLong(0);
    } finally {
      result.close();
    }
  }

  private sortCategories(categories: CategorySpend[]): void {
    for (let left = 0; left < categories.length; left++) {
      for (let right = left + 1; right < categories.length; right++) {
        const first = categories[left];
        const second = categories[right];
        const swap = second.amountCents > first.amountCents ||
          (second.amountCents === first.amountCents && second.categoryName < first.categoryName);
        if (swap) {
          categories[left] = second;
          categories[right] = first;
        }
      }
    }
  }
}
