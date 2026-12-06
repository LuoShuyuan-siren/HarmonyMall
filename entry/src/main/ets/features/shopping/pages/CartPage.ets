import { CatalogImage } from '../../catalog/components/CatalogImage';
import { appContainer } from '../../../infrastructure/AppContainer';
import { Theme } from '../../../common/theme/Theme';
import { CartLine, Order } from '../../../models/Models';
import { openRoute, RouteName } from '../../../navigation/Routes';
import { CheckoutIntent } from '../services/CheckoutIntent';
import { formatCents, formatShanghaiTime } from '../services/ShoppingSupport';
import { CartController, CartScreenModel } from '../viewmodels/ShoppingControllers';

@Component
export struct CartPage {
  @Prop @Watch('reload') shown: number = 0;
  private mounted: boolean = false;
  private revision: number = 0;
  private sessionChanged: () => void = () => { this.clear(); this.reload(); };
  @State phase: string = 'loading';
  @State message: string = '';
  @State lines: CartLine[] = [];
  @State pending: Order[] = [];
  @State totalCents: number = 0;
  @State totalQuantity: number = 0;
  @State allSelected: boolean = false;
  @State budgetNote: string = '';
  @State busy: boolean = false;
  private controller: CartController = new CartController();

  aboutToAppear(): void {
    this.mounted = true;
    appContainer.session.subscribe(this.sessionChanged);
    this.reload();
  }

  aboutToDisappear(): void {
    this.mounted = false;
    this.revision++;
    appContainer.session.unsubscribe(this.sessionChanged);
  }

  private clear(): void {
    this.lines = []; this.pending = []; this.totalCents = 0; this.totalQuantity = 0;
    this.allSelected = false; this.budgetNote = ''; this.message = ''; this.phase = 'loading';
  }

  build() {
    Column({ space: 16 }) {
      Text('购物车')
        .fontSize(28)
        .fontWeight(FontWeight.Medium)
        .fontColor(Theme.PRIMARY)
      if (this.phase === 'loading') {
        this.center('正在读取购物车', true)
      } else if (this.phase === 'unauth') {
        this.center(this.message, false)
        Button('去登录')
          .height(Theme.BUTTON_HEIGHT)
          .borderRadius(Theme.BUTTON_RADIUS)
          .backgroundColor(Theme.PRIMARY)
          .fontColor(Theme.CONTENT)
          .onClick(() => { openRoute(RouteName.LOGIN); })
      } else if (this.phase === 'error') {
        this.center(this.message, false)
        Button('重试')
          .height(Theme.BUTTON_HEIGHT)
          .borderRadius(Theme.BUTTON_RADIUS)
          .backgroundColor(Theme.PRIMARY)
          .fontColor(Theme.CONTENT)
          .onClick(() => { this.reload(); })
      } else {
        if (this.message.length > 0) {
          Text(this.message).fontSize(14).fontColor(Theme.SECONDARY)
        }
        if (this.pending.length > 0) {
          this.pendingOrders()
        }
        if (this.lines.length === 0) {
          this.center('购物车还没有商品。可以先去首页挑选。', false)
        } else {
          List({ space: 12 }) {
            ForEach(this.lines, (line: CartLine) => {
              ListItem() { this.cartRow(line) }
            }, (line: CartLine): string => line.item.id + ':' + line.item.quantity.toString() + ':' +
              line.item.selected.toString() + ':' + line.available.toString() + ':' +
              line.product.updatedAt.toString() + ':' + line.product.priceCents.toString())
          }
          .layoutWeight(1)
          .width('100%')
          this.bottomBar()
        }
      }
    }
    .width('100%')
    .height('100%')
    .padding(Theme.PAGE_MARGIN)
    .alignItems(HorizontalAlign.Start)
    .backgroundColor(Theme.PAGE)
  }

  @Builder
  center(text: string, loading: boolean) {
    Column({ space: 12 }) {
      if (loading) {
        LoadingProgress().width(32).height(32).color(Theme.PRIMARY)
      }
      Text(text).fontSize(16).fontColor(Theme.SECONDARY)
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  pendingOrders() {
    Column({ space: 8 }) {
      Text('待支付订单').fontSize(16).fontColor(Theme.PRIMARY)
      ForEach(this.pending, (order: Order) => {
        Row() {
          Text(formatShanghaiTime(order.createdAt)).fontSize(14).fontColor(Theme.SECONDARY)
          Blank()
          Text(formatCents(order.totalCents)).fontSize(14).fontColor(Theme.PRIMARY)
          Text('待支付').fontSize(14).fontColor(Theme.SECONDARY).margin({ left: 8 })
        }
        .width('100%')
        .padding(12)
        .backgroundColor(Theme.CONTENT)
        .borderRadius(Theme.CARD_RADIUS)
        .onClick(() => { openRoute(RouteName.ORDER_DETAIL, { id: order.id }); })
      }, (order: Order) => order.id)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  cartRow(line: CartLine) {
    Row({ space: 12 }) {
      Checkbox({ name: line.item.id, group: 'cart-select' })
        .select(line.item.selected)
        .selectedColor(Theme.PRIMARY)
        .onChange((value: boolean) => { this.toggle(line.item.id, value); })
      Column() {
        CatalogImage({ imageKey: line.product.imageKey, label: line.product.name })
      }
      .width(72)
      .height(72)
      .justifyContent(FlexAlign.Center)
      .backgroundColor(Theme.PAGE)
      .borderRadius(Theme.IMAGE_RADIUS)
      Column({ space: 8 }) {
        Text(line.product.name).fontSize(16).fontColor(Theme.PRIMARY).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
        if (!line.available) {
          Text('已下架').fontSize(12).fontColor(Theme.SECONDARY)
        }
        Text(formatCents(line.product.priceCents)).fontSize(14).fontColor(Theme.PRIMARY)
        Row({ space: 8 }) {
          Button('-', { type: ButtonType.Normal })
            .padding(0)
            .fontFamily('sans-serif')
            .width(36)
            .height(36)
            .fontSize(18)
            .backgroundColor(Theme.CONTENT)
            .fontColor(Theme.PRIMARY)
            .borderRadius(Theme.BUTTON_RADIUS)
            .border({ width: 1, color: Theme.DIVIDER })
            .onClick(() => { this.decrease(line); })
          Text(line.item.quantity.toString()).fontSize(16).fontColor(Theme.PRIMARY).width(28).textAlign(TextAlign.Center)
          Button('+', { type: ButtonType.Normal })
            .padding(0)
            .fontFamily('sans-serif')
            .width(36)
            .height(36)
            .fontSize(18)
            .backgroundColor(Theme.CONTENT)
            .fontColor(Theme.PRIMARY)
            .borderRadius(Theme.BUTTON_RADIUS)
            .border({ width: 1, color: Theme.DIVIDER })
            .onClick(() => { this.increase(line); })
          Blank()
          Button('删除')
            .height(36)
            .fontSize(14)
            .backgroundColor(Theme.CONTENT)
            .fontColor(Theme.SECONDARY)
            .borderRadius(Theme.BUTTON_RADIUS)
            .onClick(() => { this.confirmRemove(line); })
        }
        .width('100%')
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .padding(12)
    .alignItems(VerticalAlign.Top)
    .backgroundColor(Theme.CONTENT)
    .borderRadius(Theme.CARD_RADIUS)
  }

  @Builder
  bottomBar() {
    Column({ space: 8 }) {
      Divider().color(Theme.DIVIDER).strokeWidth(1)
      Row() {
        Checkbox({ name: 'all', group: 'cart-all' })
          .select(this.allSelected)
          .selectedColor(Theme.PRIMARY)
          .onChange((value: boolean) => { this.toggleAll(value); })
        Text('全选').fontSize(14).fontColor(Theme.PRIMARY).margin({ left: 8 })
        Blank()
        Column({ space: 4 }) {
          Text('合计 ' + formatCents(this.totalCents)).fontSize(16).fontColor(Theme.PRIMARY)
          Text('共 ' + this.totalQuantity.toString() + ' 件可购买').fontSize(12).fontColor(Theme.SECONDARY)
        }
        .alignItems(HorizontalAlign.End)
      }
      .width('100%')
      if (this.budgetNote.length > 0) {
        Text(this.budgetNote).fontSize(12).fontColor(Theme.SECONDARY)
      }
      Button('去结算')
        .width('100%')
        .height(Theme.BUTTON_HEIGHT)
        .borderRadius(Theme.BUTTON_RADIUS)
        .backgroundColor(Theme.PRIMARY)
        .fontColor(Theme.CONTENT)
        .enabled(!this.busy)
        .onClick(() => { this.checkout(); })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  private async reload(): Promise<void> {
    if (!this.mounted) { return; }
    const request = ++this.revision;
    const snapshot = appContainer.session.current();
    this.busy = true;
    try {
      const model = await this.controller.load();
      if (this.mounted && request === this.revision && appContainer.session.isCurrent(snapshot)) {
        this.apply(model);
      }
    } catch (error) {
      if (this.mounted && request === this.revision && appContainer.session.isCurrent(snapshot)) {
        this.phase = 'error';
        this.message = '购物车加载失败，请重试。';
      }
    } finally {
      if (request === this.revision) { this.busy = false; }
    }
  }

  private apply(model: CartScreenModel): void {
    this.phase = model.phase;
    this.message = model.message;
    this.lines = model.lines;
    this.pending = model.pending;
    this.totalCents = model.selectedTotalCents;
    this.totalQuantity = model.selectedQuantity;
    this.allSelected = model.allSelected;
    this.budgetNote = model.budgetNote;
  }

  private async toggle(itemId: string, selected: boolean): Promise<void> {
    if (this.busy) {
      return;
    }
    for (let index = 0; index < this.lines.length; index++) {
      if (this.lines[index].item.id === itemId && this.lines[index].item.selected === selected) {
        return;
      }
    }
    this.busy = true;
    const ids: string[] = [itemId];
    const snapshot = appContainer.session.current();
    const revision = this.revision;
    const model = await this.controller.setSelected(ids, selected);
    if (!this.mounted || revision !== this.revision || !appContainer.session.isCurrent(snapshot)) { return; }
    this.apply(model);
    this.busy = false;
  }

  private async toggleAll(selected: boolean): Promise<void> {
    if (this.busy || selected === this.allSelected) {
      return;
    }
    const ids: string[] = [];
    for (let index = 0; index < this.lines.length; index++) {
      ids.push(this.lines[index].item.id);
    }
    if (ids.length === 0) {
      return;
    }
    this.busy = true;
    const snapshot = appContainer.session.current();
    const revision = this.revision;
    const model = await this.controller.setSelected(ids, selected);
    if (!this.mounted || revision !== this.revision || !appContainer.session.isCurrent(snapshot)) { return; }
    this.apply(model);
    this.busy = false;
  }

  private async decrease(line: CartLine): Promise<void> {
    if (line.item.quantity <= 1) {
      this.message = '数量最少为 1。不需要这件商品时可以删除。';
      return;
    }
    await this.updateQuantity(line.item.id, line.item.quantity - 1);
  }

  private async increase(line: CartLine): Promise<void> {
    if (line.item.quantity >= 99) {
      this.message = '数量最多为 99。';
      return;
    }
    await this.updateQuantity(line.item.id, line.item.quantity + 1);
  }

  private async updateQuantity(itemId: string, quantity: number): Promise<void> {
    if (this.busy) {
      return;
    }
    this.busy = true;
    const snapshot = appContainer.session.current();
    const revision = this.revision;
    try {
      const model = await this.controller.setQuantity(itemId, quantity);
      if (!this.mounted || revision !== this.revision || !appContainer.session.isCurrent(snapshot)) { return; }
      this.apply(model);
    } catch (error) {
      if (this.mounted && revision === this.revision && appContainer.session.isCurrent(snapshot)) {
        this.message = '商品数量修改失败，请重试。';
      }
    } finally {
      if (revision === this.revision) { this.busy = false; }
    }
  }

  private confirmRemove(line: CartLine): void {
    AlertDialog.show({
      title: '删除商品',
      message: '确定从购物车删除这件商品吗？',
      primaryButton: {
        value: '删除',
        action: () => { this.remove(line.item.id); }
      },
      secondaryButton: {
        value: '取消',
        action: () => {}
      }
    });
  }

  private async remove(itemId: string): Promise<void> {
    if (this.busy) {
      return;
    }
    this.busy = true;
    const ids: string[] = [itemId];
    const snapshot = appContainer.session.current();
    const revision = this.revision;
    const model = await this.controller.remove(ids);
    this.apply(model);
    if (model.phase === 'ready' && model.message.length === 0) {
      this.message = '已从购物车删除。';
    }
    this.busy = false;
  }

  private checkout(): void {
    if (this.busy) {
      return;
    }
    const ids: string[] = [];
    let blocked = false;
    for (let index = 0; index < this.lines.length; index++) {
      const line = this.lines[index];
      if (line.item.selected && !line.available) {
        blocked = true;
      }
      if (line.item.selected && line.available) {
        ids.push(line.item.id);
      }
    }
    if (blocked) {
      this.message = '有选中商品已下架，请取消选择后再结算。';
      return;
    }
    if (ids.length === 0) {
      this.message = '请选择要结算的商品。';
      return;
    }
    CheckoutIntent.beginCart(ids);
  }
}
