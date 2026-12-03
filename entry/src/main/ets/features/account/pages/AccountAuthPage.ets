import { Theme } from '../../../common/theme/Theme';
import { appContainer } from '../../../infrastructure/AppContainer';
import { RouteName, appPathStack, openRoute } from '../../../navigation/Routes';
import { AccountAction, AccountMessage } from '../components/AccountAction';
import { refreshAccount } from '../viewmodels/AccountViewModel';

@Component
export struct AccountAuthPage {
  @Prop register: boolean = false;
  @State private username: string = '';
  @State private displayName: string = '';
  @State private password: string = '';
  @State private confirmation: string = '';
  @State private message: string = '';
  @State private busy: boolean = false;
  private mounted: boolean = false;

  aboutToAppear(): void { this.mounted = true; }

  aboutToDisappear(): void {
    this.mounted = false;
    this.password = '';
    this.confirmation = '';
  }

  private async submit(): Promise<void> {
    if (this.busy) { return; }
    const auth = appContainer.auth;
    if (!auth) {
      this.message = '账户服务暂不可用，请重试。';
      return;
    }
    if (this.register && this.password !== this.confirmation) {
      this.message = '两次输入的密码不一致。';
      return;
    }
    this.busy = true;
    this.message = '';
    const result = this.register ? await auth.register(this.username, this.password, this.displayName) :
      await auth.login(this.username, this.password);
    if (result.ok && !this.register) { refreshAccount(); }
    if (!this.mounted) { return; }
    this.busy = false;
    if (result.ok === false) {
      this.message = result.message;
      return;
    }
    this.password = '';
    this.confirmation = '';
    if (this.register) {
      this.getUIContext().getPromptAction().showToast({ message: '注册成功，请登录。' });
      const routes = appPathStack.getAllPathName();
      if (routes.length > 1 && routes[routes.length - 2] === RouteName.LOGIN) {
        appPathStack.pop(true);
      } else {
        appPathStack.replacePath({ name: RouteName.LOGIN });
      }
    } else {
      appPathStack.pop(true);
    }
  }

  build() {
    Scroll() {
      Column({ space: 12 }) {
        Text('用户名').fontSize(14).fontColor(Theme.PRIMARY)
        TextInput({ text: this.username, placeholder: '3–32 位字母、数字或下划线' })
          .maxLength(64).backgroundColor(Theme.CONTENT)
          .enabled(!this.busy).onChange((value: string) => { this.username = value; })
        if (this.register) {
          Text('昵称').fontSize(14).fontColor(Theme.PRIMARY)
          TextInput({ text: this.displayName, placeholder: '1–40 个字符' })
            .maxLength(40).backgroundColor(Theme.CONTENT)
            .enabled(!this.busy).onChange((value: string) => { this.displayName = value; })
        }
        Text('密码').fontSize(14).fontColor(Theme.PRIMARY)
        TextInput({ text: this.password, placeholder: '8–64 个字符' }).type(InputType.Password)
          .maxLength(64).backgroundColor(Theme.CONTENT).enabled(!this.busy)
          .onChange((value: string) => { this.password = value; })
        if (this.register) {
          Text('确认密码').fontSize(14).fontColor(Theme.PRIMARY)
          TextInput({ text: this.confirmation, placeholder: '再次输入密码' }).type(InputType.Password)
            .maxLength(64).backgroundColor(Theme.CONTENT).enabled(!this.busy)
            .onChange((value: string) => { this.confirmation = value; })
        }
        AccountMessage({ message: this.message })
        AccountAction({
          label: this.busy ? '正在提交…' : (this.register ? '注册' : '登录'),
          available: !this.busy, action: () => { this.submit(); }
        })
        if (!this.register) {
          AccountAction({
            label: '注册新账号', primary: false, available: !this.busy,
            action: () => openRoute(RouteName.REGISTER)
          })
        }
      }.alignItems(HorizontalAlign.Start).width('100%').padding(Theme.PAGE_MARGIN)
    }.align(Alignment.TopStart).width('100%').height('100%').backgroundColor(Theme.PAGE)
  }
}
