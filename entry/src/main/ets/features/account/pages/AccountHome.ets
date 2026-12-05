import { CheckinPanel } from '../../extras/components/CheckinPanel';
import { AccountAvatar } from '../components/AccountAvatar';
import { Theme } from '../../../common/theme/Theme';
import { appContainer } from '../../../infrastructure/AppContainer';
import { UserProfile } from '../../../models/Models';
import { RouteName, openRoute } from '../../../navigation/Routes';
import { AccountAction, AccountMessage } from '../components/AccountAction';
import { AccountViewModel, refreshAccount } from '../viewmodels/AccountViewModel';

@Component
export struct AccountHome {
  @StorageLink('harmonyMallAccountRevision') @Watch('load') private revision: number = 0;
  @State private user?: UserProfile = undefined;
  @State private message: string = '';
  @State private loading: boolean = true;
  @State private submitting: boolean = false;
  private readonly viewModel: AccountViewModel = new AccountViewModel();
  private request: number = 0;

  aboutToAppear(): void { this.load(); }

  private async load(): Promise<void> {
    const request = ++this.request;
    const snapshot = appContainer.session.current();
    this.user = undefined;
    this.loading = true;
    this.message = '';
    const result = await this.viewModel.currentUser();
    if (request !== this.request || !appContainer.session.isCurrent(snapshot)) { return; }
    this.loading = false;
    if (result.ok === false) { this.message = result.message; } else { this.user = result.value; }
  }

  private async logout(): Promise<void> {
    const auth = appContainer.auth;
    if (this.submitting || !auth) { return; }
    this.submitting = true;
    const result = await auth.logout();
    this.submitting = false;
    if (result.ok === false) { this.message = result.message; } else { refreshAccount(); }
  }

  private enter(route: RouteName, id?: string): void {
    if (!this.user) { openRoute(RouteName.LOGIN); return; }
    openRoute(route, { id: id });
  }

  @Builder
  icon(name: string, size: number = 28) {
    Image($rawfile('icons/' + name + '.svg')).width(size).height(size).objectFit(ImageFit.Contain)
  }

  @Builder
  shortcut(icon: string, label: string, route: RouteName) {
    Column({ space: 12 }) {
      this.icon(icon)
      Text(label).fontSize(16).fontColor(Theme.PRIMARY)
    }.layoutWeight(1).padding({ top: 16, bottom: 16 }).onClick(() => { this.enter(route); })
  }

  private unavailable(label: string): void {
    this.getUIContext().getPromptAction().showToast({ message: label + '暂未开放，当前为本地模拟交易。' });
  }

  @Builder
  orderShortcut(icon: string, label: string, supported: boolean = false) {
    Column({ space: 8 }) {
      this.icon(icon, 26)
      Text(label).fontSize(12).fontColor(Theme.SECONDARY).maxLines(1)
    }.layoutWeight(1).padding({ top: 16, bottom: 16 })
      .onClick(() => { if (icon === 'refund') { this.enter(RouteName.AFTER_SALES); } else if (supported) { this.enter(RouteName.ORDERS, 'PENDING_PAYMENT'); } else { this.unavailable(label); } })
  }

  @Builder
  menu(icon: string, label: string, route: RouteName) {
    Row({ space: 12 }) {
      this.icon(icon, 24)
      Text(label).fontSize(16).fontColor(Theme.PRIMARY).layoutWeight(1)
      this.icon('chevron', 18)
    }.width('100%').padding(16).backgroundColor(Theme.CONTENT).borderRadius(Theme.CARD_RADIUS)
      .onClick(() => { this.enter(route); })
  }

  build() {
    Scroll() {
      Column({ space: 16 }) {
        Text('我的').fontSize(28).fontWeight(FontWeight.Medium).fontColor(Theme.PRIMARY)
        Row({ space: 16 }) {
          AccountAvatar({ avatarSize: 64 })
          Column({ space: 8 }) {
            Text(this.user?.displayName ?? '登录 / 注册').fontSize(24).fontColor(Theme.PRIMARY)
            Text(this.user?.username ?? '登录后管理你的账户').fontSize(14).fontColor(Theme.SECONDARY)
          }.layoutWeight(1).alignItems(HorizontalAlign.Start).onClick(() => { this.enter(RouteName.PROFILE); })
          if (this.loading) { LoadingProgress().width(24).height(24) }
        }.width('100%').padding({ top: 16, bottom: 16 })
        Row() {
          this.shortcut('star', '收藏', RouteName.FAVORITES)
          this.shortcut('clock', '足迹', RouteName.RECENT)
          this.shortcut('bag', '我拥有的', RouteName.OWNED)
        }.width('100%').backgroundColor(Theme.CONTENT).borderRadius(Theme.CARD_RADIUS)
        Column() {
          Row() {
            Text('我的订单').fontSize(18).fontColor(Theme.PRIMARY).layoutWeight(1)
            Text('全部').fontSize(14).fontColor(Theme.SECONDARY)
            this.icon('chevron', 16)
          }.width('100%').padding({ top: 16, left: 16, right: 16 })
            .onClick(() => { this.enter(RouteName.ORDERS); })
          Row() {
            this.orderShortcut('wallet', '待付款', true)
            this.orderShortcut('box', '待发货')
            this.orderShortcut('truck', '待收货')
            this.orderShortcut('chat', '待评价')
            this.orderShortcut('refund', '退款/售后')
          }.width('100%')
        }.width('100%').backgroundColor(Theme.CONTENT).borderRadius(Theme.CARD_RADIUS)
        CheckinPanel()
        this.menu('coupon', '我的优惠券', RouteName.COUPONS)
        this.menu('pin', '收货地址', RouteName.ADDRESSES)
        this.menu('edit', '个人信息', RouteName.PROFILE)
        if (this.user) {
          Button({ type: ButtonType.Normal }) {
            Row({ space: 12 }) { this.icon('logout', 22); Text('退出登录').fontColor(Theme.SECONDARY) }
          }.width('100%').height(48).backgroundColor(Theme.PAGE).enabled(!this.submitting)
            .onClick(() => { this.logout(); })
        }
        AccountMessage({ message: this.message })
      }.width('100%').padding(Theme.PAGE_MARGIN).alignItems(HorizontalAlign.Start)
    }.width('100%').height('100%').align(Alignment.TopStart).backgroundColor(Theme.PAGE)
  }
}
