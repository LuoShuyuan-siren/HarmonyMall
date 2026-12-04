import { common } from '@kit.AbilityKit';
import { Theme } from '../../../common/theme/Theme';
import { appContainer } from '../../../infrastructure/AppContainer';
import { RouteName, openRoute } from '../../../navigation/Routes';
import { getAvatar, chooseAvatar } from '../services/AvatarStore';

@Component
export struct AccountAvatar {
  @Prop avatarSize: number = 64;
  @StorageLink('harmonyMallAccountRevision') @Watch('load') private revision: number = 0;
  @State private source: string = '';
  @State private busy: boolean = false;
  private request: number = 0;
  private changed: () => void = () => { this.source = ''; this.load(); };
  aboutToAppear(): void { appContainer.session.subscribe(this.changed); this.load(); }
  aboutToDisappear(): void { this.request++; appContainer.session.unsubscribe(this.changed); }
  private async load(): Promise<void> {
    const request = ++this.request;
    try {
      const source = await getAvatar(this.getUIContext().getHostContext() as common.UIAbilityContext);
      if (request === this.request) { this.source = source; }
    } catch (error) { if (request === this.request) { this.source = ''; } }
  }
  private async pick(): Promise<void> {
    if (this.busy) { return; }
    if (!appContainer.session.current().userId) { openRoute(RouteName.LOGIN); return; }
    this.busy = true;
    try {
      const saved = await chooseAvatar(this.getUIContext().getHostContext() as common.UIAbilityContext);
      if (saved) { await this.load(); this.getUIContext().getPromptAction().showToast({ message: '头像已更新' }); }
    } catch (error) {
      const failure = error as Error;
      this.getUIContext().getPromptAction().showToast({ message: failure.message || '头像更新失败，请重试' });
    } finally { this.busy = false; }
  }
  build() {
    Stack() {
      if (this.source) {
        Image(this.source).width('100%').height('100%').objectFit(ImageFit.Cover)
          .onError(() => { this.source = ''; })
      } else { Image($rawfile('icons/user.svg')).width(this.avatarSize * 0.56).height(this.avatarSize * 0.56) }
      if (this.busy) { LoadingProgress().width(24).height(24).color(Theme.PRIMARY) }
    }.width(this.avatarSize).height(this.avatarSize).borderRadius(this.avatarSize / 2).clip(true)
      .backgroundColor(Theme.CONTENT).accessibilityText('更换头像').onClick(() => { this.pick(); })
  }
}
