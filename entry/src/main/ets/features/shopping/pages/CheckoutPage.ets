import { Theme } from '../../../common/theme/Theme';
import { Address, QuoteLine } from '../../../models/Models';
import { ErrorCode } from '../../../models/contracts/Result';
import { appPathStack, openRoute, RouteName, RouteParams } from '../../../navigation/Routes';
import { CheckoutIntent } from '../services/CheckoutIntent';
import { formatCents } from '../services/ShoppingSupport';
import { CheckoutController, CheckoutScreenModel } from '../viewmodels/ShoppingControllers';

@Component
export struct CheckoutPage {
  @State orderId: string = '';
  @State phase: string = 'loading';
  @State message: string = '';
  @State addresses: Address[] = [];
  @State addressId: string = '';
  @State lines: QuoteLine[] = [];
  @State totalCents: number = 0;
  @State quoteId: string = '';
  @State budgetNote: string = '';
  @State busy: boolean = false;
  private controller: CheckoutController = new CheckoutController();

  aboutToAppear(): void {
    this.controller.bind(CheckoutIntent.source, CheckoutIntent.requestId);
    this.reload();
  }

  build() {
    Scroll() {
      Column({ space: 16 }) {
        if (this.phase === 'success') {
          Text('✓').fontSize(48).fontColor(Theme.PRIMARY).width('100%').textAlign(TextAlign.Center)
          Text('下单成功').fontSize(28).fontWeight(FontWeight.Medium)
            .fontColor(Theme.PRIMARY).width('100%').textAlign(TextAlign.Center)
          Text(formatCents(this.totalCents)).fontSize(24).fontColor(Theme.PRIMARY)
          Text('订单已生成，等待模拟支付。尚未发生真实扣款。').fontColor(Theme.SECONDARY)
          Button('查看订单').width('100%').height(Theme.BUTTON_HEIGHT)
            .borderRadius(Theme.BUTTON_RADIUS).backgroundColor(Theme.PRIMARY)
            .onClick(() => { appPathStack.replacePath({ name: RouteName.ORDER_DETAIL, param: { id: this.orderId } as RouteParams }); })
          Button('返回购物车').width('100%').height(Theme.BUTTON_HEIGHT)
            .borderRadius(Theme.BUTTON_RADIUS).fontColor(Theme.PRIMARY).backgroundColor(Theme.CONTENT)
            .onClick(() => { appPathStack.pop(); })
        } else if (this.phase === 'loading') {
          this.status('正在确认订单', true)
        } else if (this.phase === 'unauth') {
          this.status(this.message, false)
          Button('去登录')
            .width('100%')
            .height(Theme.BUTTON_HEIGHT)
            .borderRadius(Theme.BUTTON_RADIUS)
            .backgroundColor(Theme.PRIMARY)
            .fontColor(Theme.CONTENT)
            .onClick(() => { openRoute(RouteName.LOGIN); })
        } else if (this.phase === 'no-address') {
          this.status(this.message, false)
          Button('去添加地址')
            .width('100%')
            .height(Theme.BUTTON_HEIGHT)
            .borderRadius(Theme.BUTTON_RADIUS)
            .backgroundColor(Theme.PRIMARY)
            .fontColor(Theme.CONTENT)
            .onClick(() => { openRoute(RouteName.ADDRESSES); })
        } else if (this.phase === 'error') {
          this.status(this.message, false)
          Button('重新确认')
            .width('100%')
            .height(Theme.BUTTON_HEIGHT)
            .borderRadius(Theme.BUTTON_RADIUS)
            .backgroundColor(Theme.PRIMARY)
            .fontColor(Theme.CONTENT)
            .enabled(!this.busy)
            .onClick(() => { this.reload(); })
        } else {
          Text('确认订单').fontSize(24).fontWeight(FontWeight.Medium).fontColor(Theme.PRIMARY)
          if (this.message.length > 0) {
            Text(this.message).fontSize(14).fontColor(Theme.SECONDARY)
          }
          Text('收货地址').fontSize(16).fontColor(Theme.PRIMARY)
          ForEach(this.addresses, (address: Address) => {
            this.addressRow(address)
          }, (address: Address) => address.id)
          Text('商品').fontSize(16).fontColor(Theme.PRIMARY)
          ForEach(this.lines, (line: QuoteLine) => {
            Row() {
              Column({ space: 4 }) {
                Text(line.name).fontSize(16).fontColor(Theme.PRIMARY).maxLines(2)
                Text(formatCents(line.unitPriceCents) + ' × ' + line.quantity.toString()).fontSize(12).fontColor(Theme.SECONDARY)
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)
              Text(formatCents(line.lineTotalCents)).fontSize(16).fontColor(Theme.PRIMARY)
            }
            .width('100%')
            .padding(12)
            .backgroundColor(Theme.CONTENT)
            .borderRadius(Theme.CARD_RADIUS)
          }, (line: QuoteLine) => (line.cartItemId === undefined ? line.productId : line.cartItemId) + ':' + line.quantity.toString())
          Text('合计 ' + formatCents(this.totalCents)).fontSize(18).fontColor(Theme.PRIMARY)
          Text('请在 5 分钟内确认。价格或购物车变化后需要重新确认。').fontSize(12).fontColor(Theme.SECONDARY)
          if (this.budgetNote.length > 0) {
            Text(this.budgetNote).fontSize(12).fontColor(Theme.SECONDARY)
          }
          Text('支付为课程模拟，不会真实扣款。').fontSize(12).fontColor(Theme.SECONDARY)
          Button('提交订单')
            .width('100%')
            .height(Theme.BUTTON_HEIGHT)
            .borderRadius(Theme.BUTTON_RADIUS)
            .backgroundColor(Theme.PRIMARY)
            .fontColor(Theme.CONTENT)
            .enabled(!this.busy)
            .onClick(() => { this.submit(); })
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
  status(text: string, loading: boolean) {
    Column({ space: 12 }) {
      if (loading) {
        LoadingProgress().width(32).height(32).color(Theme.PRIMARY)
      }
      Text(text).fontSize(16).fontColor(Theme.SECONDARY)
    }
    .width('100%')
    .padding({ top: 48, bottom: 24 })
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  addressRow(address: Address) {
    Row({ space: 12 }) {
      Radio({ value: address.id, group: 'checkout-address' })
        .checked(this.addressId === address.id)
        .onChange((checked: boolean) => {
          if (checked) {
            this.pick(address.id);
          }
        })
      Column({ space: 4 }) {
        Text(address.recipient + '  ' + address.phone).fontSize(16).fontColor(Theme.PRIMARY)
        Text(address.region + ' ' + address.detail).fontSize(14).fontColor(Theme.SECONDARY)
        if (address.isDefault) {
          Text('默认地址').fontSize(12).fontColor(Theme.SECONDARY)
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
    }
    .width('100%')
    .padding(12)
    .backgroundColor(Theme.CONTENT)
    .borderRadius(Theme.CARD_RADIUS)
  }

  private async reload(): Promise<void> {
    this.busy = true;
    const model = await this.controller.load();
    this.apply(model);
    this.busy = false;
  }

  private async pick(addressId: string): Promise<void> {
    if (this.busy || addressId === this.addressId) {
      return;
    }
    this.busy = true;
    const model = await this.controller.requote(addressId);
    this.apply(model);
    this.busy = false;
  }

  private apply(model: CheckoutScreenModel): void {
    this.phase = model.phase;
    this.message = model.message;
    this.addresses = model.addresses;
    this.addressId = model.addressId;
    this.budgetNote = model.budgetNote;
    if (model.quote === undefined) {
      this.lines = [];
      this.totalCents = 0;
      this.quoteId = '';
    } else {
      this.lines = model.quote.lines;
      this.totalCents = model.quote.totalCents;
      this.quoteId = model.quote.quoteId;
    }
  }

  private async submit(): Promise<void> {
    if (this.busy || this.quoteId.length === 0) {
      return;
    }
    this.busy = true;
    const created = await this.controller.submit(this.quoteId);
    if (created.ok === false) {
      this.phase = created.code === ErrorCode.UNAUTHENTICATED ? 'unauth' : 'error';
      this.message = created.message;
      this.busy = false;
      return;
    }
    this.orderId = created.value.order.id;
    this.totalCents = created.value.order.totalCents;
    this.phase = 'success';
    this.busy = false;
  }
}
