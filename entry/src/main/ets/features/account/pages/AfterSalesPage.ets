import { Theme } from '../../../common/theme/Theme';
import { appContainer } from '../../../infrastructure/AppContainer';
import { afterSales, RefundItem } from '../../shopping/services/AfterSalesService';
import { CatalogImage } from '../../catalog/components/CatalogImage';
import { formatCents } from '../../shopping/services/ShoppingSupport';
import { openRoute, RouteName } from '../../../navigation/Routes';

@Component
export struct AfterSalesPage {
  @Prop @Watch('load') shown: number = 0;
  @State private items: RefundItem[] = [];
  @State private tab: number = 0;
  @State private loading: boolean = false;
  @State private message: string = '';
  @State private preview: string = '有售后问题？点击联系简物客服';
  private request: number = 0;
  aboutToAppear(): void { this.load(); }
  aboutToDisappear(): void { this.request++; }
  private async load(): Promise<void> {
    const request = ++this.request;
    const snapshot = appContainer.session.current();
    this.items = []; this.loading = true; this.message = ''; this.preview = '有售后问题？点击联系简物客服';
    const result = await afterSales.list();
    const messages = await afterSales.messages();
    if (request !== this.request || !appContainer.session.isCurrent(snapshot)) { return; }
    this.loading = false;
    if (result.ok === false) { this.message = result.message; return; }
    this.items = result.value;
    if (messages.ok && messages.value.length > 0) { this.preview = messages.value[messages.value.length-1].body; }
  }
  build() {
    Column({ space: 16 }) {
      Row({ space: 12 }) {
        Image($rawfile('icons/chat.svg')).width(40).height(40)
        Column({ space: 8 }) {
          Text('简物客服').fontSize(18).fontColor(Theme.PRIMARY)
          Text(this.preview).fontSize(14).fontColor(Theme.SECONDARY).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        Image($rawfile('icons/chevron.svg')).width(18).height(18)
      }.padding(16).width('100%').backgroundColor(Theme.CONTENT).borderRadius(Theme.CARD_RADIUS)
        .onClick(() => { openRoute(RouteName.SUPPORT); })
      Row() {
        ForEach(['处理中', '退款成功'], (label: string,index: number) => {
          Column({ space: 12 }) {
            Text(label).fontSize(18).fontColor(this.tab === index ? Theme.PRIMARY : Theme.SECONDARY)
            Divider().strokeWidth(this.tab === index ? 2 : 1).color(this.tab === index ? Theme.PRIMARY : Theme.DIVIDER)
          }.layoutWeight(1).onClick(() => { this.tab = index; })
        })
      }.width('100%')
      if (this.loading) { LoadingProgress().width(32).height(32) }
      if (this.message) {
        Text(this.message).fontColor(Theme.SECONDARY)
        Button('重试').backgroundColor(Theme.PRIMARY).onClick(() => { this.load(); })
      } else if (!this.loading && this.items.filter((item: RefundItem) => item.status === (this.tab === 0 ? 'PROCESSING' : 'SUCCESS')).length === 0) {
        Column({ space: 16 }) {
          Image($rawfile('icons/refund.svg')).width(40).height(40)
          Text(this.tab === 0 ? '暂无处理中的售后商品' : '暂无退款成功的商品').fontColor(Theme.SECONDARY)
          if (this.tab === 0) {
            Text('需要退款？请在已支付订单的商品下申请售后。').fontSize(14).fontColor(Theme.SECONDARY)
            Button('查看我的订单').backgroundColor(Theme.PRIMARY).onClick(() => { openRoute(RouteName.ORDERS); })
          }
        }.padding({ top: 32 }).width('100%')
      }
      List({ space: 16 }) {
        ForEach(this.items.filter((item: RefundItem) => item.status === (this.tab === 0 ? 'PROCESSING' : 'SUCCESS')), (item: RefundItem) => {
          ListItem() {
            Column({ space: 12 }) {
              Row({ space: 12 }) {
                Column() { CatalogImage({ imageKey: item.imageKey,label: item.name }) }.width(80)
                Column({ space: 8 }) {
                  Text(item.name).fontSize(16).fontColor(Theme.PRIMARY).maxLines(2)
                  Text('数量 ' + item.quantity + ' · ' + (item.status === 'SUCCESS' ? '已退款 ' : '申请退款 ') + formatCents(item.amountCents)).fontSize(14).fontColor(Theme.SECONDARY)
                  Text(item.reason).fontSize(14).fontColor(Theme.SECONDARY)
                }.layoutWeight(1).alignItems(HorizontalAlign.Start)
              }.width('100%')
              Row({ space: 12 }) {
                Text(item.status === 'SUCCESS' ? '退款成功 · 模拟退款' : '处理中 · 等待客服处理').fontSize(14).fontColor(Theme.PRIMARY).layoutWeight(1)
                Button('联系客服').backgroundColor(Theme.PRIMARY).borderRadius(Theme.BUTTON_RADIUS)
                  .onClick(() => { openRoute(RouteName.SUPPORT,{ id: item.id }); })
              }.width('100%')
            }.padding(16).width('100%').backgroundColor(Theme.CONTENT).borderRadius(Theme.CARD_RADIUS)
          }
        }, (item: RefundItem) => item.id)
      }.layoutWeight(1).width('100%')
    }.width('100%').height('100%').padding(Theme.PAGE_MARGIN).backgroundColor(Theme.PAGE)
  }
}
