import { afterSales } from '../services/AfterSalesService';
import { appContainer } from '../../../infrastructure/AppContainer';
import { PaymentPanel } from './PaymentPanel';
import { CouponLotteryPanel } from '../../extras/components/CouponLotteryPanel';
import { Theme } from '../../../common/theme/Theme';
import { OrderItem, OrderStatus } from '../../../models/Models';
import { appPathStack, openRoute, RouteName, RouteParams } from '../../../navigation/Routes';
import { formatCents, formatShanghaiTime } from '../services/ShoppingSupport';
import { OrderController, OrderScreenModel } from '../viewmodels/ShoppingControllers';

@Component
export struct OrderDetailPage {
  @State actualPaidCents: number = 0;
  @State paymentSummary: string = '';
  @State paid: boolean = false;
  @State phase: string = 'loading';
  @State message: string = '';
  @State orderId: string = '';
  @State status: string = '';
  @State totalCents: number = 0;
  @State createdAt: number = 0;
  @State recipient: string = '';
  @State phone: string = '';
  @State region: string = '';
  @State detailAddress: string = '';
  @State items: OrderItem[] = [];
  @State pending: boolean = false;
  @State busy: boolean = false;
  private controller: OrderController = new OrderController();

  aboutToAppear(): void {
    this.orderId = this.readOrderId();
    this.reload();
  }

  build() {
    Scroll() {
      Column({ space: 16 }) {
        if (this.phase === 'loading') {
          this.statusBlock('正在读取订单', true)
        } else if (this.phase === 'unauth') {
          this.statusBlock(this.message, false)
          Button('去登录')
            .width('100%')
            .height(Theme.BUTTON_HEIGHT)
            .borderRadius(Theme.BUTTON_RADIUS)
            .backgroundColor(Theme.PRIMARY)
            .fontColor(Theme.CONTENT)
            .onClick(() => { openRoute(RouteName.LOGIN); })
        } else if (this.phase === 'error') {
          this.statusBlock(this.message, false)
          Button('重试')
            .width('100%')
            .height(Theme.BUTTON_HEIGHT)
            .borderRadius(Theme.BUTTON_RADIUS)
            .backgroundColor(Theme.PRIMARY)
            .fontColor(Theme.CONTENT)
            .onClick(() => { this.reload(); })
        } else {
          Text(this.status).fontSize(24).fontWeight(FontWeight.Medium).fontColor(Theme.PRIMARY)
          if (this.message.length > 0) {
            Text(this.message).fontSize(14).fontColor(Theme.SECONDARY)
          }
          if (this.paymentSummary) { Text(this.paymentSummary).fontSize(18).fontColor(Theme.PRIMARY) }
          if (this.paid && this.actualPaidCents >= 50000) { CouponLotteryPanel({ orderId: this.orderId }) }
          Text(formatShanghaiTime(this.createdAt)).fontSize(12).fontColor(Theme.SECONDARY)
          Column({ space: 4 }) {
            Text(this.recipient + '  ' + this.phone).fontSize(16).fontColor(Theme.PRIMARY)
            Text(this.region + ' ' + this.detailAddress).fontSize(14).fontColor(Theme.SECONDARY)
          }
          .width('100%')
          .padding(12)
          .alignItems(HorizontalAlign.Start)
          .backgroundColor(Theme.CONTENT)
          .borderRadius(Theme.CARD_RADIUS)
          ForEach(this.items, (item: OrderItem) => {
            Row() {
              Column({ space: 4 }) {
                Text(item.productNameSnapshot).fontSize(16).fontColor(Theme.PRIMARY).maxLines(2)
                if (this.paid) {
                  Button('申请退款 / 查看售后').fontSize(12).backgroundColor(Theme.PAGE).fontColor(Theme.PRIMARY)
                    .borderRadius(Theme.BUTTON_RADIUS).enabled(!this.busy).onClick(() => { this.requestRefund(item); })
                }
                Text(item.categoryNameSnapshot).fontSize(12).fontColor(Theme.SECONDARY)
                Text(formatCents(item.unitPriceCents) + ' × ' + item.quantity.toString()).fontSize(12).fontColor(Theme.SECONDARY)
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)
              Text(formatCents(item.lineTotalCents)).fontSize(16).fontColor(Theme.PRIMARY)
            }
            .width('100%')
            .padding(12)
            .backgroundColor(Theme.CONTENT)
            .borderRadius(Theme.CARD_RADIUS)
          }, (item: OrderItem) => item.id)
          Text('合计 ' + formatCents(this.totalCents)).fontSize(18).fontColor(Theme.PRIMARY)
          Text('金额和地址以成交快照为准，之后修改地址或商品不会改变本订单。').fontSize(12).fontColor(Theme.SECONDARY)
          if (this.pending) {
            Text('模拟支付只改变订单状态，不会真实扣款。').fontSize(12).fontColor(Theme.SECONDARY)
            PaymentPanel({ orderId: this.orderId, totalCents: this.totalCents, onPaid: () => { this.reload(); } })
            Button('取消订单')
              .width('100%')
              .height(Theme.BUTTON_HEIGHT)
              .borderRadius(Theme.BUTTON_RADIUS)
              .backgroundColor(Theme.CONTENT)
              .fontColor(Theme.PRIMARY)
              .border({ width: 1, color: Theme.DIVIDER })
              .enabled(!this.busy)
              .onClick(() => { this.confirmCancel(); })
          }
        }
      }
      .width('100%')
      .padding(Theme.PAGE_MARGIN)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Theme.PAGE)
    .align(Alignment.TopStart)
  }

  @Builder
  statusBlock(text: string, loading: boolean) {
    Column({ space: 12 }) {
      if (loading) {
        LoadingProgress().width(32).height(32).color(Theme.PRIMARY)
      }
      Text(text).fontSize(16).fontColor(Theme.SECONDARY)
    }
    .width('100%')
    .padding({ top: 48 })
  }

  private requestRefund(item: OrderItem): void {
    this.getUIContext().showActionSheet({ title: '申请整项退款', message: item.productNameSnapshot + '（全部数量），按实付退款。请选择原因；已有申请将直接打开售后。',
      sheets: [
        { title: '不想要了', action: () => { this.applyRefund(item.id,'不想要了'); } },
        { title: '商品质量问题', action: () => { this.applyRefund(item.id,'商品质量问题'); } },
        { title: '与商品描述不符', action: () => { this.applyRefund(item.id,'与商品描述不符'); } }
      ], confirm: { value: '取消', action: () => {} } });
  }
  private async applyRefund(itemId: string, reason: string): Promise<void> {
    if (this.busy) { return; }
    const snapshot = appContainer.session.current();
    this.busy = true;
    const result = await afterSales.apply(itemId,reason);
    this.busy = false;
    if (!appContainer.session.isCurrent(snapshot)) { return; }
    if (result.ok === false) { this.message = result.message; return; }
    openRoute(RouteName.AFTER_SALES);
  }

  private readOrderId(): string {
    const index = appPathStack.size() - 1;
    if (index < 0) {
      return '';
    }
    const raw = appPathStack.getParamByIndex(index) as RouteParams | undefined;
    if (raw === undefined) {
      return '';
    }
    const params = raw as RouteParams;
    if (params.id === undefined) {
      return '';
    }
    return params.id;
  }

  private async reload(): Promise<void> {
    this.busy = true;
    const model = await this.controller.load(this.orderId);
    this.apply(model);
    this.busy = false;
  }

  private apply(model: OrderScreenModel): void {
    this.phase = model.phase;
    this.message = model.message;
    if (model.detail === undefined) {
      this.items = [];
      this.pending = false;
      return;
    }
    const order = model.detail.order;
    this.orderId = order.id;
    this.status = this.statusText(order.status);
    this.totalCents = order.totalCents;
    this.createdAt = order.createdAt;
    this.recipient = order.recipientSnapshot;
    this.phone = order.phoneSnapshot;
    this.region = order.regionSnapshot;
    this.detailAddress = order.detailSnapshot;
    this.items = model.detail.items;
    this.pending = order.status === OrderStatus.PENDING_PAYMENT;
    this.paid = order.status === OrderStatus.PAID;
    this.loadPaymentSummary();
  }

  private async loadPaymentSummary(): Promise<void> {
    this.paymentSummary = '';
    this.actualPaidCents = 0;
    const snapshot = appContainer.session.current();
    const id = this.orderId;
    try {
      const text = await appContainer.database.run(async (store): Promise<string> => {
        const rows = await store.querySql("SELECT p.method,COALESCE(p.discount_cents,0),COALESCE(p.paid_cents,o.total_cents),COALESCE((SELECT SUM(r.amount_cents) FROM refunds r JOIN order_items oi ON oi.id=r.item_id WHERE oi.order_id=o.id AND r.status='SUCCESS'),0) FROM orders o LEFT JOIN payments p ON p.order_id=o.id WHERE o.id=? AND o.user_id=?", [id,snapshot.userId ?? '']);
        try {
          if (!rows.goToFirstRow()) {
            if (this.orderId === id && appContainer.session.isCurrent(snapshot)) { this.actualPaidCents = this.totalCents; }
            return '';
          }
          if (this.orderId === id && appContainer.session.isCurrent(snapshot)) { this.actualPaidCents = rows.getLong(2) - rows.getLong(3); }
          const method = rows.isColumnNull(0) ? '' : rows.getString(0);
          return (method ? (method === 'WECHAT' ? '微信' : (method === 'ALIPAY' ? '支付宝' : '抖音')) + '模拟支付' : '订单支付') + ' · 优惠 ' + formatCents(rows.getLong(1)) + ' · 实付 ' + formatCents(rows.getLong(2)) + (rows.getLong(3) > 0 ? ' · 已退 ' + formatCents(rows.getLong(3)) : '');
        } finally { rows.close(); }
      });
      if (this.orderId === id && appContainer.session.isCurrent(snapshot)) { this.paymentSummary = text; }
    } catch (error) { /* Order remains available if receipt lookup fails. */ }
  }

  private statusText(status: OrderStatus): string {
    if (status === OrderStatus.PAID) {
      return '已支付';
    }
    if (status === OrderStatus.CANCELLED) {
      return '已取消';
    }
    return '待支付';
  }

  private async pay(): Promise<void> {
    if (this.busy) {
      return;
    }
    this.busy = true;
    const model = await this.controller.pay(this.orderId);
    this.apply(model);
    this.busy = false;
  }

  private confirmCancel(): void {
    AlertDialog.show({
      title: '取消订单',
      message: '确定取消这笔待支付订单吗？已支付订单不能取消。',
      primaryButton: {
        value: '取消订单',
        action: () => { this.cancel(); }
      },
      secondaryButton: {
        value: '保留',
        action: () => {}
      }
    });
  }

  private async cancel(): Promise<void> {
    if (this.busy) {
      return;
    }
    this.busy = true;
    const model = await this.controller.cancel(this.orderId);
    this.apply(model);
    this.busy = false;
  }
}
