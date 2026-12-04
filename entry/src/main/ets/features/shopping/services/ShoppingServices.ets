import { SessionContext } from '../../../infrastructure/SessionContext';
import { PaymentOptions } from '../../../models/Models';
import { relationalStore } from '@kit.ArkData';
import { appContainer } from '../../../infrastructure/AppContainer';
import { Address, CartView, CheckoutQuote, CheckoutSource, MonthlyStats, Order, OrderDetail, OrderQuery,
  OrderStatus, PageResult } from '../../../models/Models';
import { ErrorCode, Result } from '../../../models/contracts/Result';
import { CartService, CheckoutService, OrderService, SpendingReadPort } from '../../../models/contracts/Services';
import { ShoppingRepository, StoredQuote } from '../repositories/ShoppingRepository';
import { failure, success, validRequestId } from './ShoppingSupport';

let failNextPayment: boolean = false;
let sharedRepository: ShoppingRepository | undefined = undefined;

export function setNextSimulatedPaymentFailure(enabled: boolean): void {
  failNextPayment = enabled;
}

export class QuoteStore {
  private quotes: Map<string, StoredQuote> = new Map<string, StoredQuote>();

  save(quote: StoredQuote): void {
    const now = Date.now();
    const stale: string[] = [];
    this.quotes.forEach((item: StoredQuote, id: string) => {
      if (item.expiresAt <= now) {
        stale.push(id);
      }
    });
    for (let index = 0; index < stale.length; index++) {
      this.quotes.delete(stale[index]);
    }
    this.quotes.set(quote.quoteId, quote);
  }

  get(quoteId: string): StoredQuote | undefined {
    return this.quotes.get(quoteId);
  }

  remove(quoteId: string): void {
    this.quotes.delete(quoteId);
  }
}

export class CartServiceImpl implements CartService {
  private repository: ShoppingRepository;
  constructor(repository: ShoppingRepository) {
    this.repository = repository;
  }
  getCart(): Promise<Result<CartView>> {
    return this.repository.getCart();
  }
  add(productId: string, quantity: number): Promise<Result<CartView>> {
    return this.repository.add(productId, quantity);
  }
  setQuantity(itemId: string, quantity: number): Promise<Result<CartView>> {
    return this.repository.setQuantity(itemId, quantity);
  }
  setSelected(itemIds: string[], selected: boolean): Promise<Result<CartView>> {
    return this.repository.setSelected(itemIds, selected);
  }
  remove(itemIds: string[]): Promise<Result<CartView>> {
    return this.repository.remove(itemIds);
  }
}

export class CheckoutServiceImpl implements CheckoutService {
  private repository: ShoppingRepository;
  private quotes: QuoteStore;
  constructor(repository: ShoppingRepository, quotes: QuoteStore) {
    this.repository = repository;
    this.quotes = quotes;
  }

  quote(source: CheckoutSource, addressId: string): Promise<Result<CheckoutQuote>> {
    const now = Date.now();
    return this.repository.withSession(async (userId: string, generation: number, store: relationalStore.Transaction): Promise<Result<CheckoutQuote>> => {
      const prepared = await this.repository.prepareQuote(store, userId, generation, source, addressId, now);
      if (prepared.ok === false) {
        return failure<CheckoutQuote>(prepared.code, prepared.message, prepared.retryable);
      }
      const quote = this.toQuote(prepared.value);
      this.quotes.save(prepared.value);
      return success(quote);
    });
  }

  async createOrder(quoteId: string, clientRequestId: string): Promise<Result<OrderDetail>> {
    if (quoteId.length === 0 || !validRequestId(clientRequestId)) {
      return failure<OrderDetail>(ErrorCode.VALIDATION_ERROR, '订单请求无效，请重新确认', false);
    }
    const now = Date.now();
    const created = await this.repository.withSession(async (userId: string, generation: number, store: relationalStore.Transaction): Promise<Result<OrderDetail>> => {
      const existing = await this.repository.findOrderByRequest(store, userId, clientRequestId);
      if (existing !== undefined) {
        return this.repository.readOrderDetail(store, userId, existing.id);
      }
      const quote = this.quotes.get(quoteId);
      if (quote === undefined || quote.userId !== userId) {
        return failure<OrderDetail>(ErrorCode.NOT_FOUND, '报价不存在，请重新确认订单', false);
      }
      if (quote.generation !== generation) {
        return failure<OrderDetail>(ErrorCode.SESSION_CHANGED, '登录状态已变化，请重试', true);
      }
      if (quote.expiresAt <= now) {
        return failure<OrderDetail>(ErrorCode.QUOTE_EXPIRED, '报价已过期，请重新确认订单', false);
      }
      return this.repository.insertOrderFromQuote(store, userId, quote, clientRequestId, now);
    });
    if (created.ok) {
      this.quotes.remove(quoteId);
    }
    return created;
  }

  private toQuote(stored: StoredQuote): CheckoutQuote {
    const quote: CheckoutQuote = {
      quoteId: stored.quoteId,
      expiresAt: stored.expiresAt,
      lines: stored.lines,
      totalCents: stored.totalCents,
      address: stored.address
    };
    return quote;
  }
}

export class OrderServiceImpl implements OrderService {
  private repository: ShoppingRepository;
  private session: SessionContext;
  constructor(repository: ShoppingRepository, session: SessionContext = appContainer.session) {
    this.session = session;
    this.repository = repository;
  }

  listOrders(query: OrderQuery): Promise<Result<PageResult<Order>>> {
    return this.repository.listOrders(query);
  }

  getOrder(id: string): Promise<Result<OrderDetail>> {
    if (id.length === 0) {
      return Promise.resolve(failure<OrderDetail>(ErrorCode.VALIDATION_ERROR, '没有找到订单', false));
    }
    return this.repository.withSession(async (userId: string, generation: number, store: relationalStore.Transaction): Promise<Result<OrderDetail>> => {
      if (!this.session.isCurrent({ userId: userId, generation: generation })) {
        return failure<OrderDetail>(ErrorCode.SESSION_CHANGED, '登录状态已变化，请重试', true);
      }
      return this.repository.readOrderDetail(store, userId, id);
    });
  }

  simulatePay(id: string, options?: PaymentOptions): Promise<Result<OrderDetail>> {
    if (id.length === 0) {
      return Promise.resolve(failure<OrderDetail>(ErrorCode.VALIDATION_ERROR, '没有找到订单', false));
    }
    const now = Date.now();
    return this.repository.withSession(async (userId: string, generation: number, store: relationalStore.Transaction): Promise<Result<OrderDetail>> => {
      if (!this.session.isCurrent({ userId: userId, generation: generation })) {
        return failure<OrderDetail>(ErrorCode.SESSION_CHANGED, '登录状态已变化，请重试', true);
      }
      const order = await this.repository.findOrder(store, userId, id);
      if (order === undefined) {
        return failure<OrderDetail>(ErrorCode.NOT_FOUND, '没有找到订单', false);
      }
      if (order.status === OrderStatus.PAID) {
        return this.repository.readOrderDetail(store, userId, id);
      }
      if (order.status !== OrderStatus.PENDING_PAYMENT) {
        return failure<OrderDetail>(ErrorCode.INVALID_ORDER_STATE, '订单状态已变化，请刷新后重试', false);
      }
      if (failNextPayment) {
        failNextPayment = false;
        return failure<OrderDetail>(ErrorCode.SIMULATED_PAYMENT_FAILED, '模拟支付未完成，订单仍待支付，可以重试', true);
      }
      const method = options?.method ?? 'WECHAT';
      if (['WECHAT','ALIPAY','DOUYIN'].indexOf(method) < 0) { return failure<OrderDetail>(ErrorCode.VALIDATION_ERROR, 'Invalid payment method', false); }
      let discount = 0;
      const couponId = options?.couponId;
      if (couponId) {
        const rows = await store.querySql('SELECT amount_cents FROM coupons WHERE id=? AND user_id=? AND NOT EXISTS(SELECT 1 FROM payments WHERE coupon_id=coupons.id)', [couponId,userId]);
        try {
          if (!rows.goToFirstRow()) { return failure<OrderDetail>(ErrorCode.VALIDATION_ERROR, '优惠券不可用', false); }
          discount = Math.min(order.totalCents, rows.getLong(0));
        } finally { rows.close(); }
      }
      const detail = await this.repository.readOrderDetail(store,userId,id);
      if (detail.ok === false) { return detail; }
      await store.execute('INSERT INTO payments VALUES(?,?,?,?,?,?,?)', [id,userId,couponId ?? null,method,discount,order.totalCents-discount,now]);
      let remaining = discount;
      for (const item of detail.value.items) {
        const deduction = Math.min(item.lineTotalCents,remaining); remaining -= deduction;
        await store.execute('INSERT INTO payment_items VALUES(?,?)', [item.id,item.lineTotalCents-deduction]);
      }
      return this.repository.markPaid(store, userId, id, now);
    });
  }

  cancel(id: string): Promise<Result<OrderDetail>> {
    if (id.length === 0) {
      return Promise.resolve(failure<OrderDetail>(ErrorCode.VALIDATION_ERROR, '没有找到订单', false));
    }
    const now = Date.now();
    return this.repository.withSession(async (userId: string, generation: number, store: relationalStore.Transaction): Promise<Result<OrderDetail>> => {
      if (!this.session.isCurrent({ userId: userId, generation: generation })) {
        return failure<OrderDetail>(ErrorCode.SESSION_CHANGED, '登录状态已变化，请重试', true);
      }
      const order = await this.repository.findOrder(store, userId, id);
      if (order === undefined) {
        return failure<OrderDetail>(ErrorCode.NOT_FOUND, '没有找到订单', false);
      }
      if (order.status !== OrderStatus.PENDING_PAYMENT) {
        return failure<OrderDetail>(ErrorCode.INVALID_ORDER_STATE, '订单状态已变化，请刷新后重试', false);
      }
      return this.repository.markCancelled(store, userId, id, now);
    });
  }
}

export class SpendingReadPortImpl implements SpendingReadPort {
  private repository: ShoppingRepository;
  constructor(repository: ShoppingRepository) {
    this.repository = repository;
  }
  getMonthlySpend(month: string): Promise<Result<MonthlyStats>> {
    return this.repository.getMonthlySpend(month);
  }
}

export function registerShoppingServices(): void {
  if (sharedRepository === undefined) {
    sharedRepository = new ShoppingRepository(appContainer.database, appContainer.session);
  }
  const repository = sharedRepository;
  if (appContainer.cart === undefined) {
    appContainer.cart = new CartServiceImpl(repository);
  }
  if (appContainer.checkout === undefined) {
    appContainer.checkout = new CheckoutServiceImpl(repository, new QuoteStore());
  }
  if (appContainer.orders === undefined) {
    appContainer.orders = new OrderServiceImpl(repository);
  }
  if (appContainer.spending === undefined) {
    appContainer.spending = new SpendingReadPortImpl(repository);
  }
}

export function listShoppingAddresses(): Promise<Result<Address[]>> {
  registerShoppingServices();
  if (appContainer.addresses !== undefined) {
    return appContainer.addresses.list();
  }
  if (sharedRepository === undefined) {
    return Promise.resolve(failure<Address[]>(ErrorCode.STORAGE_ERROR, '购物服务尚未就绪，请稍后重试', true));
  }
  return sharedRepository.listAddresses();
}
