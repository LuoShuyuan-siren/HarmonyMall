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

  build() {
    Scroll() {
      Column({ space: 16 }) {
        Text('我的').fontSize(28).fontWeight(FontWeight.Medium).fontColor(Theme.PRIMARY)
        if (this.loading) {
          LoadingProgress().width(32).height(32).color(Theme.PRIMARY)
        } else if (this.user) {
          Column({ space: 8 }) {
            Text(this.user.displayName).fontSize(22).fontWeight(FontWeight.Medium).fontColor(Theme.PRIMARY)
            Text(this.user.username).fontSize(14).fontColor(Theme.SECONDARY)
          }.alignItems(HorizontalAlign.Start).width('100%').padding(16)
            .backgroundColor(Theme.CONTENT).borderRadius(Theme.CARD_RADIUS)
          AccountAction({
            label: '历史订单', primary: false, available: !this.submitting, action: () => openRoute(RouteName.ORDERS)
          })
          AccountAction({
            label: '收货地址', primary: false, available: !this.submitting, action: () => openRoute(RouteName.ADDRESSES)
          })
          AccountAction({
            label: '个人信息', primary: false, available: !this.submitting, action: () => openRoute(RouteName.PROFILE)
          })
          AccountAction({
            label: this.submitting ? '正在退出…' : '退出登录', primary: false, available: !this.submitting,
            action: () => { this.logout(); }
          })
          AccountMessage({ message: this.message })
        } else if (this.message) {
          AccountMessage({ message: this.message })
          AccountAction({ label: '重试', action: () => { this.load(); } })
        } else {
          AccountAction({ label: '登录', action: () => openRoute(RouteName.LOGIN) })
          AccountAction({ label: '注册', primary: false, action: () => openRoute(RouteName.REGISTER) })
        }
      }.width('100%').padding(Theme.PAGE_MARGIN).alignItems(HorizontalAlign.Start)
    }.width('100%').height('100%').align(Alignment.TopStart).backgroundColor(Theme.PAGE)
  }
}
