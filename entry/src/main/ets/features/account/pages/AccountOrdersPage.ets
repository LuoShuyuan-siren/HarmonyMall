import { Theme } from '../../../common/theme/Theme';
import { appContainer } from '../../../infrastructure/AppContainer';
import { Order, OrderStatus } from '../../../models/Models';
import { RouteName, openRoute } from '../../../navigation/Routes';
import { AccountAction, AccountMessage } from '../components/AccountAction';
import { AccountViewModel, orderAmount, orderStatusText } from '../viewmodels/AccountViewModel';

@Component
export struct AccountOrdersPage {
  @Prop filter?: OrderStatus = undefined;
  @Prop @Watch('reload') shown: number = 0;
  @State private items: Order[] = [];
  @State private message: string = '';
  @State private loading: boolean = true;
  @State private more: boolean = false;
  private page: number = 0;
  private request: number = 0;
  private readonly viewModel: AccountViewModel = new AccountViewModel();

  aboutToAppear(): void { this.reload(); }

  private reload(): void {
    this.items = [];
    this.page = 0;
    this.more = false;
    this.load(1);
  }

  private async load(page: number): Promise<void> {
    const request = ++this.request;
    const snapshot = appContainer.session.current();
    this.loading = true;
    this.message = '';
    const result = this.filter && appContainer.orders ?
      await appContainer.orders.listOrders({ status: this.filter, page: page, pageSize: 20 }) :
      await this.viewModel.orders(page);
    if (request !== this.request || !appContainer.session.isCurrent(snapshot)) { return; }
    this.loading = false;
    if (result.ok === false) {
      this.message = result.message;
      return;
    }
    this.items = page === 1 ? result.value.items : this.items.concat(result.value.items);
    this.page = result.value.page;
    this.more = result.value.hasMore;
  }

  @Builder
  orderCard(order: Order) {
    Button({ type: ButtonType.Normal }) {
      Column({ space: 8 }) {
        Row() {
          Text(orderStatusText(order.status)).fontSize(16).fontWeight(FontWeight.Medium)
            .fontColor(Theme.PRIMARY).layoutWeight(1)
          Text(orderAmount(order.totalCents)).fontSize(16).fontColor(Theme.PRIMARY)
        }.width('100%')
        Text(new Date(order.createdAt).toLocaleString('zh-CN')).fontSize(14).fontColor(Theme.SECONDARY)
      }.alignItems(HorizontalAlign.Start).width('100%').padding(16)
    }.width('100%').backgroundColor(Theme.CONTENT).borderRadius(Theme.CARD_RADIUS)
      .onClick(() => { openRoute(RouteName.ORDER_DETAIL, { id: order.id }); })
  }

  build() {
    List({ space: 12 }) {
      ForEach(this.items, (order: Order) => {
        ListItem() { this.orderCard(order) }
      }, (order: Order) => order.id)
      if (this.loading) {
        ListItem() { LoadingProgress().width(32).height(32).color(Theme.PRIMARY) }
      } else if (this.message) {
        ListItem() {
          Column({ space: 12 }) {
            AccountMessage({ message: this.message })
            if (appContainer.session.current().userId === undefined) {
              AccountAction({ label: '登录', action: () => openRoute(RouteName.LOGIN) })
            } else {
              AccountAction({ label: '重试', action: () => { this.load(this.page + 1); } })
            }
          }.alignItems(HorizontalAlign.Start)
        }
      } else if (this.items.length === 0) {
        ListItem() { AccountMessage({ message: '暂无历史订单。' }) }
      } else if (this.more) {
        ListItem() { AccountAction({ label: '加载更多', action: () => { this.load(this.page + 1); } }) }
      } else {
        ListItem() { AccountMessage({ message: '已显示全部订单。' }) }
      }
    }.width('100%').height('100%').padding(Theme.PAGE_MARGIN).backgroundColor(Theme.PAGE)
  }
}
