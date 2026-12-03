import { Theme } from '../../../common/theme/Theme';
import { appContainer } from '../../../infrastructure/AppContainer';
import { Address, AddressInput, SessionSnapshot } from '../../../models/Models';
import { Result } from '../../../models/contracts/Result';
import { RouteName, openRoute } from '../../../navigation/Routes';
import { AccountAction, AccountMessage } from '../components/AccountAction';

@Component
export struct AccountAddressesPage {
  @Prop @Watch('load') shown: number = 0;
  @Link dirty: boolean;
  @State private addresses: Address[] = [];
  @State private loading: boolean = true;
  @State private busy: boolean = false;
  @State private editing: boolean = false;
  @State private loaded: boolean = false;
  @State private message: string = '';
  @State private recipient: string = '';
  @State private phone: string = '';
  @State private region: string = '';
  @State private detail: string = '';
  @State private makeDefault: boolean = false;
  private editedId?: string;
  private owner?: SessionSnapshot;
  private request: number = 0;

  aboutToAppear(): void { this.load(); }

  private async load(): Promise<void> {
    if (this.busy) { return; }
    if (this.editing) {
      if (this.owner && appContainer.session.isCurrent(this.owner)) { return; }
      this.closeEditor();
    }
    const request = ++this.request;
    const snapshot = appContainer.session.current();
    const service = appContainer.addresses;
    this.loading = true;
    this.loaded = false;
    this.addresses = [];
    this.message = '';
    if (service) {
      const result = await service.list();
      if (request !== this.request || !appContainer.session.isCurrent(snapshot)) { return; }
      if (result.ok === false) {
        this.message = result.message;
      } else {
        this.addresses = result.value;
        this.loaded = true;
      }
    } else {
      this.message = '收货地址服务暂不可用，请重试。';
    }
    this.loading = false;
  }

  private edit(address?: Address): void {
    this.owner = appContainer.session.current();
    this.editedId = address?.id;
    this.recipient = address?.recipient ?? '';
    this.phone = address?.phone ?? '';
    this.region = address?.region ?? '';
    this.detail = address?.detail ?? '';
    this.makeDefault = address?.isDefault ?? this.addresses.length === 0;
    this.dirty = false;
    this.message = '';
    this.editing = true;
  }

  private closeEditor(): void {
    this.owner = undefined;
    this.dirty = false;
    this.editing = false;
    this.message = '';
  }

  private cancel(): void {
    if (!this.dirty) {
      this.closeEditor();
      return;
    }
    this.getUIContext().showAlertDialog({
      title: '放弃修改？', message: '本次编辑尚未保存。',
      primaryButton: { value: '继续编辑', action: () => {} },
      secondaryButton: { value: '放弃修改', action: () => { this.closeEditor(); } }
    });
  }

  private async complete<T>(operation: () => Promise<Result<T>>, closeEditor: boolean = false): Promise<void> {
    if (this.busy) { return; }
    this.busy = true;
    this.message = '';
    const result = await operation();
    this.busy = false;
    if (result.ok === false) {
      this.message = result.message;
      return;
    }
    if (closeEditor) { this.closeEditor(); }
    await this.load();
  }

  private save(): void {
    if (!this.owner || !appContainer.session.isCurrent(this.owner)) {
      this.load();
      return;
    }
    const service = appContainer.addresses;
    if (!service) {
      this.message = '收货地址服务暂不可用，请重试。';
      return;
    }
    const input: AddressInput = {
      recipient: this.recipient, phone: this.phone, region: this.region,
      detail: this.detail, isDefault: this.makeDefault
    };
    const id = this.editedId;
    this.complete<Address>(() => id === undefined ? service.create(input) : service.update(id, input), true);
  }

  private setDefault(id: string): void {
    const service = appContainer.addresses;
    if (service) { this.complete<Address>(() => service.setDefault(id)); }
  }

  private confirmDelete(id: string): void {
    const service = appContainer.addresses;
    if (!service) { return; }
    const snapshot = appContainer.session.current();
    this.getUIContext().showAlertDialog({
      title: '删除收货地址？', message: '该地址将从你的地址列表中移除。',
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: {
        value: '删除',
        action: () => {
          if (appContainer.session.isCurrent(snapshot)) { this.complete<void>(() => service.remove(id)); }
        }
      }
    });
  }

  @Builder
  editor() {
    Text(this.editedId ? '编辑地址' : '新增地址').fontSize(20).fontColor(Theme.PRIMARY)
    Text('收件人').fontSize(14).fontColor(Theme.PRIMARY)
    TextInput({ text: this.recipient, placeholder: '收件人姓名' })
      .maxLength(40).backgroundColor(Theme.CONTENT).enabled(!this.busy)
      .onChange((value: string) => { this.recipient = value; this.dirty = true; })
    Text('联系电话').fontSize(14).fontColor(Theme.PRIMARY)
    TextInput({ text: this.phone, placeholder: '联系电话' }).type(InputType.PhoneNumber)
      .maxLength(32).backgroundColor(Theme.CONTENT).enabled(!this.busy)
      .onChange((value: string) => { this.phone = value; this.dirty = true; })
    Text('所在地区').fontSize(14).fontColor(Theme.PRIMARY)
    TextInput({ text: this.region, placeholder: '省市区' })
      .maxLength(120).backgroundColor(Theme.CONTENT).enabled(!this.busy)
      .onChange((value: string) => { this.region = value; this.dirty = true; })
    Text('详细地址').fontSize(14).fontColor(Theme.PRIMARY)
    TextArea({ text: this.detail, placeholder: '街道、楼栋、门牌号' })
      .maxLength(200).backgroundColor(Theme.CONTENT).enabled(!this.busy)
      .onChange((value: string) => { this.detail = value; this.dirty = true; })
    Row({ space: 12 }) {
      Text('设为默认地址').fontSize(14).fontColor(Theme.PRIMARY)
      Toggle({ type: ToggleType.Switch, isOn: this.makeDefault }).selectedColor(Theme.PRIMARY)
        .enabled(!this.busy && this.addresses.length > 0 &&
          !(this.editedId !== undefined && this.addresses.length === 1))
        .onChange((value: boolean) => { this.makeDefault = value; this.dirty = true; })
    }
    AccountMessage({ message: this.message })
    AccountAction({
      label: this.busy ? '正在保存…' : '保存地址', available: !this.busy,
      action: () => { this.save(); }
    })
    AccountAction({ label: '取消编辑', primary: false, available: !this.busy, action: () => { this.cancel(); } })
  }

  @Builder
  addressCard(address: Address) {
    Column({ space: 8 }) {
      Text(address.recipient + (address.isDefault ? ' · 默认地址' : ''))
        .fontSize(16).fontWeight(FontWeight.Medium).fontColor(Theme.PRIMARY)
      Text(address.phone).fontSize(14).fontColor(Theme.SECONDARY)
      Text(address.region + ' ' + address.detail).fontSize(14).fontColor(Theme.PRIMARY)
      Row({ space: 8 }) {
        Button('编辑', { type: ButtonType.Normal }).backgroundColor(Theme.PAGE).fontColor(Theme.PRIMARY)
          .borderRadius(Theme.BUTTON_RADIUS).enabled(!this.busy).onClick(() => this.edit(address))
        if (!address.isDefault) {
          Button('设为默认', { type: ButtonType.Normal }).backgroundColor(Theme.PAGE).fontColor(Theme.PRIMARY)
            .borderRadius(Theme.BUTTON_RADIUS).enabled(!this.busy).onClick(() => this.setDefault(address.id))
        }
        Button('删除', { type: ButtonType.Normal }).backgroundColor(Theme.PAGE).fontColor(Theme.PRIMARY)
          .borderRadius(Theme.BUTTON_RADIUS).enabled(!this.busy).onClick(() => this.confirmDelete(address.id))
      }
    }.alignItems(HorizontalAlign.Start).width('100%').padding(16)
      .backgroundColor(Theme.CONTENT).borderRadius(Theme.CARD_RADIUS)
  }

  build() {
    Scroll() {
      Column({ space: 12 }) {
        if (this.editing) {
          this.editor()
        } else if (this.loading) {
          LoadingProgress().width(32).height(32).color(Theme.PRIMARY)
        } else {
          AccountMessage({ message: this.message })
          if (this.loaded) {
            if (this.addresses.length === 0) { AccountMessage({ message: '暂无收货地址。' }) }
            ForEach(this.addresses, (address: Address) => {
              this.addressCard(address)
            }, (address: Address) => address.id + ':' + address.updatedAt.toString() + ':' + address.isDefault)
            AccountAction({ label: '新增地址', available: !this.busy, action: () => this.edit() })
          } else if (appContainer.session.current().userId === undefined) {
            AccountAction({ label: '登录', action: () => openRoute(RouteName.LOGIN) })
          } else {
            AccountAction({ label: '重试', action: () => { this.load(); } })
          }
        }
      }.alignItems(HorizontalAlign.Start).width('100%').padding(Theme.PAGE_MARGIN)
    }.align(Alignment.TopStart).width('100%').height('100%').backgroundColor(Theme.PAGE)
  }
}
