import { AccountAvatar } from '../components/AccountAvatar';
import { Theme } from '../../../common/theme/Theme';
import { appContainer } from '../../../infrastructure/AppContainer';
import { SessionSnapshot } from '../../../models/Models';
import { RouteName, appPathStack, openRoute } from '../../../navigation/Routes';
import { AccountAction, AccountMessage } from '../components/AccountAction';
import { AccountViewModel, refreshAccount } from '../viewmodels/AccountViewModel';

@Component
export struct AccountProfilePage {
  @Prop @Watch('load') shown: number = 0;
  @Link dirty: boolean;
  @State private username: string = '';
  @State private displayName: string = '';
  @State private originalName: string = '';
  @State private message: string = '';
  @State private loading: boolean = true;
  @State private busy: boolean = false;
  private readonly viewModel: AccountViewModel = new AccountViewModel();
  private request: number = 0;
  private mounted: boolean = false;
  private owner?: SessionSnapshot;

  aboutToAppear(): void {
    this.mounted = true;
    this.load();
  }

  aboutToDisappear(): void { this.mounted = false; }

  private async load(): Promise<void> {
    if (this.busy || (this.dirty && this.owner && appContainer.session.isCurrent(this.owner))) { return; }
    this.dirty = false;
    this.owner = undefined;
    const request = ++this.request;
    const snapshot = appContainer.session.current();
    this.loading = true;
    this.username = '';
    this.displayName = '';
    this.originalName = '';
    this.message = '';
    const result = await this.viewModel.currentUser();
    if (request !== this.request || !appContainer.session.isCurrent(snapshot)) { return; }
    this.loading = false;
    if (result.ok === false) {
      this.message = result.message;
    } else if (result.value) {
      this.owner = snapshot;
      this.username = result.value.username;
      this.displayName = result.value.displayName;
      this.originalName = result.value.displayName;
    } else {
      this.message = '请先登录后修改个人信息。';
    }
  }

  private async save(): Promise<void> {
    if (this.busy || !this.dirty) { return; }
    if (!this.owner || !appContainer.session.isCurrent(this.owner)) {
      this.load();
      return;
    }
    const profile = appContainer.profile;
    if (!profile) {
      this.message = '个人信息服务暂不可用，请重试。';
      return;
    }
    this.busy = true;
    const result = await profile.updateDisplayName(this.displayName);
    this.busy = false;
    if (result.ok === false) {
      this.message = result.message;
    } else {
      refreshAccount();
      if (!this.mounted) { return; }
      this.dirty = false;
      appPathStack.pop(true);
    }
  }

  build() {
    Scroll() {
      Column({ space: 12 }) {
        if (this.loading) {
          LoadingProgress().width(32).height(32).color(Theme.PRIMARY)
        } else if (this.username) {
          AccountAvatar({ avatarSize: 80 })
          Text('点击头像从相册更换').fontColor(Theme.SECONDARY).fontSize(14)
          Text('用户名').fontSize(14).fontColor(Theme.SECONDARY)
          Text(this.username).fontSize(18).fontColor(Theme.PRIMARY)
          Text('昵称').fontSize(14).fontColor(Theme.PRIMARY)
          TextInput({ text: this.displayName, placeholder: '1–40 个字符' })
            .maxLength(40).backgroundColor(Theme.CONTENT).enabled(!this.busy)
            .onChange((value: string) => {
              this.displayName = value;
              this.dirty = value !== this.originalName;
            })
          AccountAction({
            label: this.busy ? '正在保存…' : '保存', available: this.dirty && !this.busy,
            action: () => { this.save(); }
          })
        } else if (appContainer.session.current().userId === undefined) {
          AccountAction({ label: '登录', action: () => openRoute(RouteName.LOGIN) })
        } else {
          AccountAction({ label: '重试', action: () => { this.load(); } })
        }
        AccountMessage({ message: this.message })
      }.alignItems(HorizontalAlign.Start).width('100%').padding(Theme.PAGE_MARGIN)
    }.align(Alignment.TopStart).width('100%').height('100%').backgroundColor(Theme.PAGE)
  }
}
