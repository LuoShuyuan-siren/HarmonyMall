import { appContainer } from '../../../infrastructure/AppContainer';
import { Address, CartLine, CheckoutQuote, CheckoutSource, Order, OrderDetail, OrderStatus } from '../../../models/Models';
import { ErrorCode, Result } from '../../../models/contracts/Result';
import { currentShanghaiMonth, failure, formatCents } from '../services/ShoppingSupport';
import { listShoppingAddresses, registerShoppingServices } from '../services/ShoppingServices';

export class CartScreenModel {
  phase: string = 'loading';
  message: string = '';
  lines: CartLine[] = [];
  selectedTotalCents: number = 0;
  selectedQuantity: number = 0;
  allSelected: boolean = false;
  budgetNote: string = '';
  pending: Order[] = [];
}

export class CheckoutScreenModel {
  phase: string = 'loading';
  message: string = '';
  addresses: Address[] = [];
  addressId: string = '';
  quote?: CheckoutQuote;
  budgetNote: string = '';
  requestId: string = '';
}

export class OrderScreenModel {
  phase: string = 'loading';
  message: string = '';
  detail?: OrderDetail;
}

export class CartController {
  async load(): Promise<CartScreenModel> {
    registerShoppingServices();
    const model = new CartScreenModel();
    const cart = appContainer.cart;
    if (cart === undefined) {
      model.phase = 'error';
      model.message = '购物服务尚未就绪，请稍后重试。';
      return model;
    }
    const loaded = await cart.getCart();
    if (loaded.ok === false) {
      model.phase = loaded.code === ErrorCode.UNAUTHENTICATED ? 'unauth' : 'error';
      model.message = loaded.message;
      return model;
    }
    model.phase = 'ready';
    model.lines = loaded.value.items;
    model.selectedTotalCents = loaded.value.selectedTotalCents;
    model.selectedQuantity = loaded.value.selectedQuantity;
    model.allSelected = loaded.value.items.length > 0;
    for (let index = 0; index < loaded.value.items.length; index++) {
      if (!loaded.value.items[index].item.selected) {
        model.allSelected = false;
        break;
      }
    }
    model.budgetNote = await describeBudget(loaded.value.selectedTotalCents);
    const orders = appContainer.orders;
    if (orders !== undefined) {
      const pending = await orders.listOrders({ status: OrderStatus.PENDING_PAYMENT, page: 1, pageSize: 5 });
      if (pending.ok) {
        model.pending = pending.value.items;
      }
    }
    return model;
  }

  async setQuantity(itemId: string, quantity: number): Promise<CartScreenModel> {
    const cart = appContainer.cart;
    if (cart === undefined) {
      return this.load();
    }
    const updated = await cart.setQuantity(itemId, quantity);
    const model = await this.load();
    if (updated.ok === false && model.phase === 'ready') {
      model.message = updated.message;
    }
    return model;
  }

  async setSelected(itemIds: string[], selected: boolean): Promise<CartScreenModel> {
    const cart = appContainer.cart;
    if (cart === undefined) {
      return this.load();
    }
    const updated = await cart.setSelected(itemIds, selected);
    const model = await this.load();
    if (updated.ok === false && model.phase === 'ready') {
      model.message = updated.message;
    }
    return model;
  }

  async remove(itemIds: string[]): Promise<CartScreenModel> {
    const cart = appContainer.cart;
    if (cart === undefined) {
      return this.load();
    }
    const updated = await cart.remove(itemIds);
    const model = await this.load();
    if (updated.ok === false && model.phase === 'ready') {
      model.message = updated.message;
    }
    return model;
  }
}

export class CheckoutController {
  private source?: CheckoutSource;
  private requestId: string = '';

  bind(source: CheckoutSource | undefined, requestId: string): void {
    this.source = source;
    this.requestId = requestId;
  }

  async load(): Promise<CheckoutScreenModel> {
    registerShoppingServices();
    const model = new CheckoutScreenModel();
    model.requestId = this.requestId;
    if (this.source === undefined || this.requestId.length === 0) {
      model.phase = 'error';
      model.message = '没有可结算的商品，请返回购物车重新选择。';
      return model;
    }
    const listed = await listShoppingAddresses();
    if (listed.ok === false) {
      model.phase = listed.code === ErrorCode.UNAUTHENTICATED ? 'unauth' : 'error';
      model.message = listed.message;
      return model;
    }
    if (listed.value.length === 0) {
      model.phase = 'no-address';
      model.message = '还没有收货地址。请先在个人中心添加地址后再结算。';
      return model;
    }
    model.addresses = listed.value;
    model.addressId = listed.value[0].id;
    for (let index = 0; index < listed.value.length; index++) {
      if (listed.value[index].isDefault) {
        model.addressId = listed.value[index].id;
        break;
      }
    }
    return this.quoteAddress(model, model.addressId);
  }

  async requote(addressId: string): Promise<CheckoutScreenModel> {
    const model = new CheckoutScreenModel();
    model.requestId = this.requestId;
    model.addressId = addressId;
    const listed = await listShoppingAddresses();
    if (listed.ok === false) {
      model.phase = listed.code === ErrorCode.UNAUTHENTICATED ? 'unauth' : 'error';
      model.message = listed.message;
      return model;
    }
    model.addresses = listed.value;
    return this.quoteAddress(model, addressId);
  }

  submit(quoteId: string): Promise<Result<OrderDetail>> {
    const checkout = appContainer.checkout;
    if (checkout === undefined || quoteId.length === 0) {
      return Promise.resolve(failure<OrderDetail>(ErrorCode.STORAGE_ERROR, '购物服务尚未就绪，请稍后重试', true));
    }
    return checkout.createOrder(quoteId, this.requestId);
  }

  private async quoteAddress(model: CheckoutScreenModel, addressId: string): Promise<CheckoutScreenModel> {
    const checkout = appContainer.checkout;
    const source = this.source;
    if (checkout === undefined || source === undefined) {
      model.phase = 'error';
      model.message = '购物服务尚未就绪，请稍后重试。';
      return model;
    }
    const quoted = await checkout.quote(source, addressId);
    if (quoted.ok === false) {
      model.phase = 'error';
      model.message = quoted.message;
      model.quote = undefined;
      return model;
    }
    model.phase = 'ready';
    model.quote = quoted.value;
    model.addressId = addressId;
    model.message = '';
    model.budgetNote = await describeBudget(quoted.value.totalCents);
    return model;
  }
}

export class OrderController {
  async load(orderId: string): Promise<OrderScreenModel> {
    registerShoppingServices();
    const model = new OrderScreenModel();
    if (orderId.length === 0) {
      model.phase = 'error';
      model.message = '没有找到订单。';
      return model;
    }
    const orders = appContainer.orders;
    if (orders === undefined) {
      model.phase = 'error';
      model.message = '购物服务尚未就绪，请稍后重试。';
      return model;
    }
    const loaded = await orders.getOrder(orderId);
    if (loaded.ok === false) {
      model.phase = loaded.code === ErrorCode.UNAUTHENTICATED ? 'unauth' : 'error';
      model.message = loaded.message;
      return model;
    }
    model.phase = 'ready';
    model.detail = loaded.value;
    return model;
  }

  async pay(orderId: string): Promise<OrderScreenModel> {
    const orders = appContainer.orders;
    const model = new OrderScreenModel();
    if (orders === undefined) {
      model.phase = 'error';
      model.message = '购物服务尚未就绪，请稍后重试。';
      return model;
    }
    const paid = await orders.simulatePay(orderId);
    const refreshed = await this.load(orderId);
    if (paid.ok === false) {
      refreshed.message = paid.message;
      return refreshed;
    }
    refreshed.message = '模拟支付成功。这是课程演示，没有发生真实扣款。';
    return refreshed;
  }

  async cancel(orderId: string): Promise<OrderScreenModel> {
    const orders = appContainer.orders;
    if (orders === undefined) {
      const model = new OrderScreenModel();
      model.phase = 'error';
      model.message = '购物服务尚未就绪，请稍后重试。';
      return model;
    }
    const cancelled = await orders.cancel(orderId);
    const refreshed = await this.load(orderId);
    if (cancelled.ok === false) {
      refreshed.message = cancelled.message;
      return refreshed;
    }
    refreshed.message = '订单已取消。未支付订单不计入消费。';
    return refreshed;
  }
}

async function describeBudget(projectedCents: number): Promise<string> {
  const budget = appContainer.budget;
  if (budget === undefined) {
    return '';
  }
  const impact = await budget.getImpact(currentShanghaiMonth(Date.now()), projectedCents);
  if (impact.ok === false) {
    return '';
  }
  const value = impact.value;
  if (value.limitCents === undefined) {
    return '本月还没有设置预算。本次金额只是预计，支付成功前不会计入实际消费。';
  }
  if (value.projectedRemainingCents === undefined) {
    return '';
  }
  const remaining = formatCents(value.projectedRemainingCents);
  if (value.exceedsBudget) {
    return '预计会超出本月预算，仍然可以继续结算。预计剩余 ' + remaining + '。支付成功前不计入实际消费。';
  }
  return '本月预计剩余 ' + remaining + '。支付成功前不计入实际消费。';
}
