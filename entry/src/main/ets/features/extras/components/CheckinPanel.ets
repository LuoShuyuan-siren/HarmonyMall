import { Theme } from '../../../common/theme/Theme';
import { appContainer } from '../../../infrastructure/AppContainer';
import { checkin } from '../services/CheckinService';
import { formatCents } from '../../shopping/services/ShoppingSupport';
import { RouteName, openRoute } from '../../../navigation/Routes';

@Component
export struct CheckinPanel {
  @StorageLink('harmonyMallAccountRevision') @Watch('refresh') private revision: number = 0;
  @State private total: number = 0;
  @State private signed: boolean = false;
  @State private busy: boolean = false;
  @State private message: string = '';
  private request: number = 0;
  aboutToAppear(): void { this.refresh(); }
  aboutToDisappear(): void { this.request++; }
  private refresh(): void { this.load(false); }
  private async load(sign: boolean): Promise<void> {
    const request = ++this.request;
    const snapshot = appContainer.session.current();
    if (!snapshot.userId) { this.total = 0; this.signed = false; this.busy = false; this.message = ''; return; }
    this.busy = true;
    const result = await checkin(sign);
    if (request !== this.request || !appContainer.session.isCurrent(snapshot)) { return; }
    this.busy = false;
    if (result.ok === false) { this.message = result.message; return; }
    this.total = result.value.total;
    this.signed = result.value.signedToday;
    this.message = result.value.rewardCents > 0 ? '签到奖励已到账：' + formatCents(result.value.rewardCents) + ' 优惠券' : '';
  }
  build() {
    Column({ space: 12 }) {
      Row({ space: 12 }) {
        Image($rawfile('icons/calendar.svg')).width(24).height(24)
        Text('签到领券').fontSize(18).fontColor(Theme.PRIMARY).layoutWeight(1)
        Button(this.busy ? '加载中…' : (this.signed ? '今日已签到' : '签到'))
          .height(Theme.BUTTON_HEIGHT).borderRadius(Theme.BUTTON_RADIUS).backgroundColor(Theme.PRIMARY)
          .enabled(!this.busy && !this.signed)
          .onClick(() => {
            if (!appContainer.session.current().userId) { openRoute(RouteName.LOGIN); }
            else { this.load(true); }
          })
      }.width('100%')
      Text('累计签到 ' + this.total + ' 天 · 距下次奖励 ' + (30 - this.total % 30) + ' 天').fontSize(14).fontColor(Theme.SECONDARY)
      Text('每天签到一次，每累计30天随机送0.5～99元优惠券，漏签不清零。').fontSize(14).fontColor(Theme.SECONDARY)
      if (this.message) { Text(this.message).fontSize(14).fontColor(Theme.PRIMARY) }
    }.width('100%').padding(16).alignItems(HorizontalAlign.Start)
      .backgroundColor(Theme.CONTENT).borderRadius(Theme.CARD_RADIUS)
      .onVisibleAreaChange([0.0, 1.0], (visible: boolean) => { if (visible && !this.busy) { this.refresh(); } })
  }
}
