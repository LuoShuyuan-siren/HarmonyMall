import { Theme } from '../../../common/theme/Theme';
import { appContainer } from '../../../infrastructure/AppContainer';
import { getOrderCoupon } from '../services/CouponLottery';
import { formatCents } from '../../shopping/services/ShoppingSupport';

@Component
export struct CouponLotteryPanel {
  @Prop orderId: string = '';
  @State amount: number = 0;
  @State busy: boolean = false;
  @State message: string = '';
  aboutToAppear(): void { this.load(false); }
  private async load(draw: boolean): Promise<void> {
    if (this.busy) { return; }
    const snapshot = appContainer.session.current();
    this.busy = true;
    const result = await getOrderCoupon(this.orderId, draw);
    this.busy = false;
    if (!appContainer.session.isCurrent(snapshot)) { this.amount = 0; return; }
    if (result.ok === false) { this.message = result.message; return; }
    this.message = '';
    this.amount = result.value?.amountCents ?? 0;
  }
  build() {
    Column({ space: 12 }) {
      Text('满500元 · 优惠券抽奖').fontSize(18).fontColor(Theme.PRIMARY)
      Text('每笔已支付订单限抽一次，100%获得优惠券。').fontColor(Theme.SECONDARY)
      if (this.amount > 0) {
        Text('已获得 ' + formatCents(this.amount) + ' 优惠券').fontSize(24).fontColor(Theme.PRIMARY)
        Text('已保存至本账号，可在支付时使用，每笔限一张。').fontColor(Theme.SECONDARY)
      } else {
        Button(this.busy ? '正在抽取…' : '抽取优惠券').enabled(!this.busy)
          .height(Theme.BUTTON_HEIGHT).borderRadius(Theme.BUTTON_RADIUS).backgroundColor(Theme.PRIMARY)
          .onClick(() => { this.load(true); })
      }
      if (this.message.length > 0) { Text(this.message).fontColor(Theme.SECONDARY) }
    }.width('100%').padding(16).backgroundColor(Theme.CONTENT).borderRadius(Theme.CARD_RADIUS)
  }
}
