import { Theme } from '../../../common/theme/Theme';

@Component
export struct AccountAction {
  @Prop label: string = '';
  @Prop primary: boolean = true;
  @Prop available: boolean = true;
  action: () => void = () => {};

  build() {
    Button(this.label, { type: ButtonType.Normal })
      .width('100%')
      .height(Theme.BUTTON_HEIGHT)
      .borderRadius(Theme.BUTTON_RADIUS)
      .backgroundColor(this.primary ? Theme.PRIMARY : Theme.CONTENT)
      .fontColor(this.primary ? Theme.CONTENT : Theme.PRIMARY)
      .border({ width: this.primary ? 0 : 1, color: Theme.DIVIDER })
      .enabled(this.available)
      .onClick(() => this.action())
  }
}

@Component
export struct AccountMessage {
  @Prop message: string = '';

  build() {
    if (this.message.length > 0) {
      Text(this.message)
        .fontSize(14)
        .fontColor(Theme.SECONDARY)
        .width('100%')
    }
  }
}
