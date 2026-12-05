import { Theme } from '../../../common/theme/Theme';
import { appContainer } from '../../../infrastructure/AppContainer';
import { afterSales, RefundItem, SupportMessage } from '../../shopping/services/AfterSalesService';
import { formatCents } from '../../shopping/services/ShoppingSupport';

@Component
export struct SupportChatPage {
  @Prop refundId: string = '';
  @Prop @Watch('load') shown: number = 0;
  @State private messages: SupportMessage[] = [];
  @State private refund?: RefundItem = undefined;
  @State private draft: string = '';
  @State private busy: boolean = false;
  @State private loading: boolean = true;
  @State private error: string = '';
  private request: number = 0;
  private scroller: Scroller = new Scroller();
  aboutToAppear(): void { this.load(); }
  aboutToDisappear(): void { this.request++; }
  private async load(): Promise<void> {
    const request = ++this.request;
    const snapshot = appContainer.session.current();
    this.loading = true; this.error = ''; this.refund = undefined; this.messages = [];
    const result = await afterSales.messages();
    const refunds = await afterSales.list();
    if (request !== this.request || !appContainer.session.isCurrent(snapshot)) { return; }
    this.loading = false;
    if (result.ok === false) { this.error = result.message; return; }
    this.messages = result.value;
    if (refunds.ok === false) { this.error = refunds.message; }
    else { this.refund = refunds.value.find((item: RefundItem) => item.id === this.refundId); }
  }
  private async send(): Promise<void> {
    if (this.busy || !this.draft.trim()) { return; }
    const snapshot = appContainer.session.current();
    this.busy = true;
    const result = await afterSales.send(this.draft);
    this.busy = false;
    if (!appContainer.session.isCurrent(snapshot)) { this.draft = ''; this.messages = []; return; }
    if (result.ok === false) { this.error = result.message; return; }
    this.draft = ''; await this.load(); this.scroller.scrollEdge(Edge.Bottom);
  }
  private confirm(): void {
    const refund = this.refund;
    if (!refund || this.busy) { return; }
    this.getUIContext().showAlertDialog({ title: '确认模拟退款',message: '将该商品的实付 ' + formatCents(refund.amountCents) + ' 标记为退款成功，消费统计同步扣除；不会退回真实资金。',
      primaryButton: { value: '确认退款', action: () => { this.complete(refund.id); } },
      secondaryButton: { value: '暂不处理', action: () => {} } });
  }
  private async complete(id: string): Promise<void> {
    const snapshot = appContainer.session.current();
    this.busy = true;
    const result = await afterSales.complete(id);
    this.busy = false;
    if (!appContainer.session.isCurrent(snapshot)) { return; }
    if (result.ok === false) { this.error = result.message; return; }
    await this.load(); this.scroller.scrollEdge(Edge.Bottom);
  }
  build() {
    Column({ space: 12 }) {
      Text('本地模拟客服 · 消息仅保存在当前设备').fontSize(12).fontColor(Theme.SECONDARY)
      if (this.refund) {
        Column({ space: 8 }) {
          Text(this.refund.name).fontSize(16).fontColor(Theme.PRIMARY)
          Text((this.refund.status === 'SUCCESS' ? '退款成功 ' : '申请退款 ') + formatCents(this.refund.amountCents)).fontColor(Theme.SECONDARY)
          if (this.refund.status === 'PROCESSING') {
            Button('确认模拟退款').backgroundColor(Theme.PRIMARY).borderRadius(Theme.BUTTON_RADIUS).enabled(!this.busy)
              .onClick(() => { this.confirm(); })
          }
        }.width('100%').padding(16).backgroundColor(Theme.CONTENT).borderRadius(Theme.CARD_RADIUS)
      }
      Scroll(this.scroller) {
        Column({ space: 16 }) {
          if (this.loading) { LoadingProgress().width(32).height(32) }
          if (!this.loading && this.messages.length === 0) { Text('您好，我是简物模拟客服。请描述您遇到的问题。').fontColor(Theme.SECONDARY) }
          ForEach(this.messages, (message: SupportMessage) => {
            Column({ space: 8 }) {
              Text(message.sender === 'USER' ? '我' : '简物客服').fontSize(12).fontColor(Theme.SECONDARY)
              Text(message.body).fontSize(16).fontColor(Theme.PRIMARY).padding(12)
                .backgroundColor(message.sender === 'USER' ? Theme.DIVIDER : Theme.CONTENT).borderRadius(Theme.CARD_RADIUS)
            }.width('100%').alignItems(message.sender === 'USER' ? HorizontalAlign.End : HorizontalAlign.Start)
          }, (message: SupportMessage) => message.id)
        }.width('100%')
      }.width('100%').layoutWeight(1)
      if (this.error) {
        Text(this.error).fontColor(Theme.SECONDARY)
        Button('重新加载').backgroundColor(Theme.PRIMARY).onClick(() => { this.load(); })
      }
      Row({ space: 8 }) {
        TextInput({ placeholder: '请输入消息',text: this.draft }).layoutWeight(1).maxLength(500)
          .backgroundColor(Theme.CONTENT).borderRadius(Theme.BUTTON_RADIUS).onChange((value: string) => { this.draft = value; })
        Button(this.busy ? '处理中' : '发送').height(Theme.BUTTON_HEIGHT).backgroundColor(Theme.PRIMARY)
          .borderRadius(Theme.BUTTON_RADIUS).enabled(!this.loading && !this.busy && this.draft.trim().length > 0).onClick(() => { this.send(); })
      }.width('100%')
    }.width('100%').height('100%').padding(Theme.PAGE_MARGIN).backgroundColor(Theme.PAGE)
  }
}
