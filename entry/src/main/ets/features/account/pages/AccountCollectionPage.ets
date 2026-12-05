import { Theme } from '../../../common/theme/Theme';
import { appContainer } from '../../../infrastructure/AppContainer';
import { Product, OrderStatus } from '../../../models/Models';
import { RouteName, openRoute } from '../../../navigation/Routes';
import { catalogRecentViews } from '../../catalog/viewmodels/CatalogRecentViews';
import { CatalogImage } from '../../catalog/components/CatalogImage';
import { formatCents } from '../../shopping/services/ShoppingSupport';

interface CollectionItem { id: string; title: string; subtitle: string; imageKey?: string; orderId?: string; }
@Component
export struct AccountCollectionPage {
  @Prop kind: string = '';
  @Prop @Watch('load') shown: number = 0;
  @State items: CollectionItem[] = [];
  @State loading: boolean = false;
  @State message: string = '';
  private request: number = 0;
  private recent: (products: Product[]) => void = (products: Product[]) => {
    this.items = products.map((p: Product): CollectionItem => ({ id: p.id, title: p.name, subtitle: formatCents(p.priceCents), imageKey: p.imageKey }));
    this.loading = false;
  };
  aboutToAppear(): void {
    if (this.kind === RouteName.RECENT) { catalogRecentViews.subscribe(this.recent); }
    this.load();
  }
  aboutToDisappear(): void { this.request++; catalogRecentViews.unsubscribe(this.recent); }
  private async load(): Promise<void> {
    const request = ++this.request;
    const snapshot = appContainer.session.current();
    this.items = []; this.message = ''; this.loading = true;
    try {
      if (this.kind === RouteName.RECENT) { await catalogRecentViews.refresh(); return; }
      if (!snapshot.userId) { this.message = '请先登录'; return; }
      const items: CollectionItem[] = [];
      if (this.kind === RouteName.COUPONS) {
        await appContainer.database.run(async (store) => {
          if (!appContainer.session.isCurrent(snapshot)) { return; }
          const rows = await store.querySql('SELECT id,order_id,amount_cents,created_at,EXISTS(SELECT 1 FROM payments WHERE coupon_id=coupons.id) AS used FROM coupons WHERE user_id=? ORDER BY created_at DESC', [snapshot.userId ?? '']);
          try {
            while (rows.goToNextRow()) {
              items.push({ id: rows.getString(0), orderId: rows.isColumnNull(1) ? undefined : rows.getString(1), title: formatCents(rows.getLong(2)) + ' 优惠券', subtitle: rows.getLong(4) === 1 ? '已使用' : '可用 · 每笔支付限一张' });
            }
          } finally { rows.close(); }
        });
      } else {
        const service = appContainer.orders;
        if (!service) { throw new Error('Order service unavailable'); }
        const products = new Set<string>();
        let page = 1;
        let more = true;
        while (more && appContainer.session.isCurrent(snapshot)) {
          const result = await service.listOrders({ status: OrderStatus.PAID, page: page, pageSize: 50 });
          if (result.ok === false) { throw new Error(result.message); }
          for (const order of result.value.items) {
            const detail = await service.getOrder(order.id);
            if (detail.ok === false) { throw new Error(detail.message); }
            for (const item of detail.value.items) {
              if (!products.has(item.productId)) {
                products.add(item.productId);
                items.push({ id: item.productId, title: item.productNameSnapshot, subtitle: '已购买 · ' + formatCents(item.unitPriceCents), imageKey: item.imageKeySnapshot, orderId: order.id });
              }
            }
          }
          page++; more = result.value.hasMore;
        }
      }
      if (request === this.request && appContainer.session.isCurrent(snapshot)) { this.items = items; }
    } catch (error) { if (request === this.request) { this.message = '加载失败，请重试'; } }
    finally { if (request === this.request) { this.loading = false; } }
  }
  build() {
    Scroll() {
      Column({ space: 16 }) {
        if (this.loading) { LoadingProgress().width(32).height(32) }
        if (this.message) {
          Text(this.message).fontColor(Theme.SECONDARY)
          Button('重试').backgroundColor(Theme.PRIMARY).onClick(() => { this.load(); })
        } else if (!this.loading && this.items.length === 0) {
          Text(this.kind === RouteName.RECENT ? '暂无浏览足迹' : (this.kind === RouteName.COUPONS ? '暂无优惠券' : '暂无已购买商品')).fontColor(Theme.SECONDARY)
        }
        if (this.kind === RouteName.RECENT && this.items.length > 0) {
          Button('清空足迹').fontColor(Theme.PRIMARY).backgroundColor(Theme.CONTENT).onClick(() => { catalogRecentViews.clear(); })
        }
        ForEach(this.items, (item: CollectionItem) => {
          Row({ space: 16 }) {
            if (item.imageKey) { Column() { CatalogImage({ imageKey: item.imageKey, label: item.title }) }.width(80) }
            else { Image($rawfile('icons/coupon.svg')).width(32).height(32) }
            Column({ space: 8 }) {
              Text(item.title).fontSize(18).fontColor(Theme.PRIMARY)
              Text(item.subtitle).fontSize(14).fontColor(Theme.SECONDARY)
            }.layoutWeight(1).alignItems(HorizontalAlign.Start)
            Image($rawfile('icons/chevron.svg')).width(16).height(16)
          }.width('100%').padding(16).backgroundColor(Theme.CONTENT).borderRadius(Theme.CARD_RADIUS)
            .onClick(() => {
              if (this.kind === RouteName.COUPONS && !item.orderId) { return; }
              if (item.orderId) { openRoute(RouteName.ORDER_DETAIL, { id: item.orderId }); }
              else { openRoute(RouteName.PRODUCT_DETAIL, { id: item.id }); }
            })
        }, (item: CollectionItem) => item.id)
      }.width('100%').padding(Theme.PAGE_MARGIN).alignItems(HorizontalAlign.Start)
    }.width('100%').height('100%').backgroundColor(Theme.PAGE)
  }
}
