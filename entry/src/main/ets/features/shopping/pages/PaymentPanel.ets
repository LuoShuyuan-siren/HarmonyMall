import { Theme } from '../../../common/theme/Theme';
import { appContainer } from '../../../infrastructure/AppContainer';
import { formatCents } from '../services/ShoppingSupport';
interface PaymentCoupon { id: string; amount: number; }
@Component
export struct PaymentPanel {
  @Prop orderId: string = '';
  @Prop totalCents: number = 0;
  onPaid: () => void = () => {};
  @State coupons: PaymentCoupon[] = [];
  @State selected: string = '';
  @State discount: number = 0;
  @State method: string = 'WECHAT';
  @State busy: boolean = false;
  @State message: string = '';
  aboutToAppear(): void { this.load(); }
  private async load(): Promise<void> {
    const snapshot = appContainer.session.current();
    try {
      const coupons: PaymentCoupon[] = [];
      await appContainer.database.run(async (store) => {
        if (!appContainer.session.isCurrent(snapshot)) { return; }
        const rows = await store.querySql('SELECT id,amount_cents FROM coupons WHERE user_id=? AND NOT EXISTS(SELECT 1 FROM payments WHERE coupon_id=coupons.id) ORDER BY amount_cents DESC', [snapshot.userId ?? '']);
        try { while (rows.goToNextRow()) { coupons.push({ id: rows.getString(0), amount: rows.getLong(1) }); } }
        finally { rows.close(); }
      });
      if (appContainer.session.isCurrent(snapshot)) { this.coupons = coupons; }
    } catch (error) { this.message = '优惠券加载失败，可重试或不使用优惠券'; }
  }
  private async pay(): Promise<void> {
    if (this.busy || !appContainer.orders) { return; }
    this.busy = true;
    const snapshot = appContainer.session.current();
    try {
      const result = await appContainer.orders.simulatePay(this.orderId, { method: this.method, couponId: this.selected || undefined });
      if (!appContainer.session.isCurrent(snapshot)) { return; }
      if (result.ok === false) { this.message = result.message; await this.load(); }
      else { this.onPaid(); }
    } catch (error) { this.message = '支付失败，请重试'; }
    finally { this.busy = false; }
  }
  build() {
    Column({ space: 12 }) {
      Text('选择优惠券（限1张）').fontSize(18).fontColor(Theme.PRIMARY)
      Row() {
        Radio({ value: '', group: 'payment-coupon' }).checked(!this.selected).enabled(!this.busy)
          .onChange((checked: boolean) => { if (checked) { this.selected = ''; this.discount = 0; } })
        Text('不使用优惠券').fontColor(Theme.PRIMARY)
      }
      ForEach(this.coupons, (coupon: PaymentCoupon) => {
        Row() {
          Radio({ value: coupon.id, group: 'payment-coupon' }).checked(this.selected === coupon.id).enabled(!this.busy)
            .onChange((checked: boolean) => { if (checked) { this.selected = coupon.id; this.discount = Math.min(coupon.amount,this.totalCents); } })
          Text(formatCents(coupon.amount) + ' 优惠券').fontColor(Theme.PRIMARY)
        }
      }, (coupon: PaymentCoupon) => coupon.id)
      if (this.coupons.length === 0) { Text('暂无可用优惠券').fontColor(Theme.SECONDARY) }
      Text('支付方式（模拟）').fontSize(18).fontColor(Theme.PRIMARY)
      ForEach(['WECHAT','ALIPAY','DOUYIN'], (method: string) => {
        Row() {
          Radio({ value: method, group: 'payment-method' }).checked(this.method === method).enabled(!this.busy)
            .onChange((checked: boolean) => { if (checked) { this.method = method; } })
          Text(method === 'WECHAT' ? '微信支付' : (method === 'ALIPAY' ? '支付宝支付' : '抖音支付')).fontColor(Theme.PRIMARY)
        }
      }, (method: string) => method)
      Text('优惠 ' + formatCents(this.discount) + ' · 应付 ' + formatCents(this.totalCents-this.discount)).fontSize(20).fontColor(Theme.PRIMARY)
      Text('仅模拟支付，不调用第三方支付或真实扣款。').fontSize(12).fontColor(Theme.SECONDARY)
      if (this.message) {
        Text(this.message).fontColor(Theme.SECONDARY)
        Button('重新加载优惠券').enabled(!this.busy).onClick(() => { this.load(); })
      }
      Button(this.busy ? '正在支付…' : '确认模拟支付').width('100%').height(Theme.BUTTON_HEIGHT)
        .borderRadius(Theme.BUTTON_RADIUS).backgroundColor(Theme.PRIMARY).enabled(!this.busy).onClick(() => { this.pay(); })
    }.width('100%').alignItems(HorizontalAlign.Start).padding(16).backgroundColor(Theme.CONTENT).borderRadius(Theme.CARD_RADIUS)
  }
}
