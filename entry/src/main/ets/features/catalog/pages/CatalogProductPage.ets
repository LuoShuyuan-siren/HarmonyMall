import { CatalogGallery } from '../components/CatalogGallery';
import { getCatalogImageKeys } from '../services/CatalogSpecifications';
import { Theme } from '../../../common/theme/Theme';
import { lineTotal } from '../../../common/utils/DomainRules';
import { appContainer } from '../../../infrastructure/AppContainer';
import { BudgetImpact, Product, SessionSnapshot } from '../../../models/Models';
import { ErrorCode } from '../../../models/contracts/Result';
import { openRoute, RouteName } from '../../../navigation/Routes';
import { CatalogComparisonSheet } from '../components/CatalogComparisonSheet';
import { formatCatalogPrice } from '../components/CatalogFormatting';
import { CatalogImage } from '../components/CatalogImage';
import { CatalogProductCard } from '../components/CatalogProductCard';
import { CatalogSpecifications, getCatalogSpecifications } from '../services/CatalogSpecifications';
import { catalogComparison } from '../viewmodels/CatalogComparison';
import { CatalogDetailViewModel, catalogQuantityLimit } from '../viewmodels/CatalogDetailViewModel';
import { catalogRecentViews } from '../viewmodels/CatalogRecentViews';

@Component
export struct CatalogProductPage {
  @Prop productId: string = '';
  @Prop @Watch('refreshSession') shown: number = 0;
  @State private product: Product | undefined = undefined;
  @State private loading: boolean = true;
  @State private error: string = '';
  @State private retryable: boolean = false;
  @State private quantity: number = 1;
  @State private loggedIn: boolean = false;
  @State private added: boolean = false;
  @State private saved: boolean = false;
  @State private favoriteReady: boolean = false;
  @State private adding: boolean = false;
  @State private saving: boolean = false;
  @State private cartFeedback: string = '';
  @State private favoriteFeedback: string = '';
  @State private budget: BudgetImpact | undefined = undefined;
  @State private budgetFeedback: string = '';
  @State private related: Product[] = [];
  @State private relatedLoading: boolean = false;
  @State private relatedFailed: boolean = false;
  @State private comparison: Product[] = [];
  @State private comparisonOpen: boolean = false;
  @State private comparisonFeedback: string = '';
  private readonly model: CatalogDetailViewModel = new CatalogDetailViewModel();
  private session: SessionSnapshot = appContainer.session.current();
  private live: boolean = false;
  private favoriteRevision: number = 0;
  private budgetRevision: number = 0;
  private relatedRevision: number = 0;

  aboutToAppear(): void {
    this.live = true;
    this.load();
  }

  aboutToDisappear(): void {
    this.live = false;
    this.relatedRevision++;
  }

  private async load(): Promise<void> {
    this.loading = true;
    this.error = '';
    const session = appContainer.session.current();
    const result = await this.model.load(this.productId);
    if (!this.live) {
      return;
    }
    if (result.ok === true) {
      this.product = result.value;
      this.quantity = 1;
      if (appContainer.session.isCurrent(session)) {
        catalogRecentViews.record(result.value);
      }
      this.refreshSession();
      this.loadRelated(result.value);
    } else {
      this.error = result.message;
      this.retryable = result.retryable;
    }
    this.loading = false;
  }

  private async loadRelated(item: Product): Promise<void> {
    const revision = ++this.relatedRevision;
    this.related = [];
    this.relatedLoading = true;
    this.relatedFailed = false;
    const result = await this.model.relatedProducts(item);
    if (!this.live || revision !== this.relatedRevision || this.product?.id !== item.id) {
      return;
    }
    this.relatedLoading = false;
    if (result.ok === true) {
      this.related = result.value;
    } else {
      this.relatedFailed = true;
    }
  }

  private refreshSession(): void {
    if (!appContainer.session.isCurrent(this.session)) {
      this.session = appContainer.session.current();
      this.saved = false;
      this.added = false;
      this.cartFeedback = '';
      this.favoriteFeedback = '';
      this.comparisonOpen = false;
    }
    this.comparisonFeedback = '';
    this.comparison = catalogComparison.current();
    this.loggedIn = this.session.userId !== undefined;
    const product = this.product;
    if (product) {
      this.readFavorite(product);
      this.readBudget(product);
    }
  }

  private toggleComparison(product: Product): void {
    this.comparisonFeedback = catalogComparison.toggle(product);
    this.comparison = catalogComparison.current();
  }

  @Builder
  comparisonSheet() {
    CatalogComparisonSheet({
      products: this.comparison,
      onRemove: (id: string): void => {
        catalogComparison.remove(id);
        this.comparison = catalogComparison.current();
        this.comparisonFeedback = '';
      }
    })
  }

  @Builder
  specificationRow(label: string, value: string) {
    Row({ space: 10 }) {
      Text(label).width(66).fontSize(14).fontColor(Theme.SECONDARY)
      Text(value).layoutWeight(1).fontSize(14).fontColor(Theme.PRIMARY)
    }
    .width('100%')
    .alignItems(VerticalAlign.Top)
  }

  @Builder
  specificationCard(spec: CatalogSpecifications | undefined) {
    Column({ space: 8 }) {
      Text('商品规格').fontSize(17).fontWeight(FontWeight.Medium).fontColor(Theme.PRIMARY)
      if (spec) {
        this.specificationRow('材质', spec.material)
        this.specificationRow('尺寸', spec.size)
        this.specificationRow('其他规格', spec.detail)
      } else {
        Text('暂无规格信息').fontSize(14).fontColor(Theme.SECONDARY)
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding(12)
    .borderRadius(Theme.CARD_RADIUS)
    .backgroundColor(Theme.CONTENT)
  }

  @Builder
  comparisonActions(item: Product) {
    Column({ space: 8 }) {
      Row({ space: 8 }) {
        Button(this.comparison.some((product: Product): boolean => product.id === item.id) ? '移除对比' : '加入对比')
          .layoutWeight(1).height(44).fontColor(Theme.PRIMARY).backgroundColor(Theme.CONTENT)
          .borderRadius(Theme.BUTTON_RADIUS)
          .onClick(() => { this.toggleComparison(item); })
        if (this.comparison.length > 0) {
          Button('查看对比（' + this.comparison.length + '/2）')
            .layoutWeight(1).height(44).backgroundColor(Theme.PRIMARY).borderRadius(Theme.BUTTON_RADIUS)
            .onClick(() => { this.comparisonOpen = true; })
        }
      }
      .width('100%')
      if (this.comparisonFeedback) {
        Text(this.comparisonFeedback).fontSize(13).fontColor(Theme.SECONDARY)
      } else if (this.comparison.length === 1 &&
        this.comparison.some((product: Product): boolean => product.id === item.id)) {
        Text('再选一件同分类商品即可对比。').fontSize(13).fontColor(Theme.SECONDARY)
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  private async readFavorite(product: Product): Promise<void> {
    const version = ++this.favoriteRevision;
    this.favoriteReady = false;
    const session = this.session;
    const favorites = appContainer.favorites;
    if (!session.userId || !favorites) {
      return;
    }
    try {
      const result = await favorites.contains(product.id);
      if (this.live && appContainer.session.isCurrent(session) && version === this.favoriteRevision) {
        if (result.ok === true) {
          this.saved = result.value;
          this.favoriteFeedback = '';
          this.favoriteReady = true;
        } else {
          this.favoriteFeedback = result.message;
        }
      }
    } catch (error) {
      if (this.live && appContainer.session.isCurrent(session) && version === this.favoriteRevision) {
        this.favoriteFeedback = '收藏状态读取失败。';
      }
    }
  }

  private async readBudget(product: Product): Promise<void> {
    const version = ++this.budgetRevision;
    const session = this.session;
    this.budget = undefined;
    this.budgetFeedback = '';
    if (!session.userId || !product.isActive || !appContainer.budget) {
      return;
    }
    try {
      const result = await this.model.budgetImpact(product, this.quantity);
      if (result && this.live && appContainer.session.isCurrent(session) && version === this.budgetRevision) {
        if (result.ok === true) {
          this.budget = result.value;
        } else {
          this.budgetFeedback = result.message;
        }
      }
    } catch (error) {
      if (this.live && appContainer.session.isCurrent(session) && version === this.budgetRevision) {
        this.budgetFeedback = '暂时无法计算预算影响。';
      }
    }
  }

  private changeQuantity(product: Product, delta: number): void {
    const next = this.quantity + delta;
    if (next >= 1 && next <= catalogQuantityLimit(product.priceCents)) {
      this.quantity = next;
      this.added = false;
      this.cartFeedback = '';
      this.readBudget(product);
    }
  }

  private async addToCart(product: Product): Promise<void> {
    if (!product.isActive || this.adding) {
      return;
    }
    const session = appContainer.session.current();
    if (!session.userId) {
      openRoute(RouteName.LOGIN);
      return;
    }
    this.adding = true;
    this.added = false;
    this.cartFeedback = '';
    try {
      const result = await this.model.add(product, this.quantity);
      if (this.live && appContainer.session.isCurrent(session)) {
        if (result.ok === true) {
          this.added = true;
          this.cartFeedback = '已加入购物车';
        } else if (result.code === ErrorCode.UNAUTHENTICATED) {
          openRoute(RouteName.LOGIN);
        } else {
          this.cartFeedback = result.message;
        }
      }
    } catch (error) {
      if (this.live && appContainer.session.isCurrent(session)) {
        this.cartFeedback = '加入购物车失败，请重试。';
      }
    } finally {
      if (this.live) {
        this.adding = false;
      }
    }
  }

  private async toggleFavorite(product: Product): Promise<void> {
    if (this.saving) {
      return;
    }
    const session = appContainer.session.current();
    if (!session.userId) {
      openRoute(RouteName.LOGIN);
      return;
    }
    if (!this.favoriteReady) {
      this.readFavorite(product);
      return;
    }
    const favorites = appContainer.favorites;
    if (!favorites) {
      return;
    }
    this.saving = true;
    this.favoriteFeedback = '';
    const version = ++this.favoriteRevision;
    try {
      const result = await favorites.setFavorite(product.id, !this.saved);
      if (this.live && appContainer.session.isCurrent(session) && version === this.favoriteRevision) {
        if (result.ok === true) {
          this.saved = result.value;
        } else if (result.code === ErrorCode.UNAUTHENTICATED) {
          openRoute(RouteName.LOGIN);
        } else {
          this.favoriteFeedback = result.message;
        }
      }
    } catch (error) {
      if (this.live && appContainer.session.isCurrent(session) && version === this.favoriteRevision) {
        this.favoriteFeedback = '收藏更新失败，请重试。';
      }
    } finally {
      if (this.live) {
        this.saving = false;
      }
    }
  }

  @Builder
  quantityPicker(item: Product) {
    Row({ space: 8 }) {
      Text('数量').fontSize(15).fontColor(Theme.PRIMARY)
      Blank()
      Button('−')
        .width(44).height(44).borderRadius(Theme.BUTTON_RADIUS)
        .backgroundColor(Theme.CONTENT).fontColor(Theme.PRIMARY)
        .enabled(this.quantity > 1 && !this.adding)
        .accessibilityText('减少数量')
        .onClick(() => { this.changeQuantity(item, -1); })
      Text(this.quantity.toString())
        .fontSize(16).fontColor(Theme.PRIMARY).width(24).textAlign(TextAlign.Center)
      Button('+')
        .width(44).height(44).borderRadius(Theme.BUTTON_RADIUS)
        .backgroundColor(Theme.CONTENT).fontColor(Theme.PRIMARY)
        .enabled(this.quantity < catalogQuantityLimit(item.priceCents) && !this.adding)
        .accessibilityText('增加数量')
        .onClick(() => { this.changeQuantity(item, 1); })
    }
    .width('100%')
  }

  @Builder
  budgetCard(impact: BudgetImpact) {
    Column({ space: 8 }) {
      Text('本月预算').fontWeight(FontWeight.Medium).fontColor(Theme.PRIMARY)
      if (impact.limitCents === undefined) {
        Text('尚未设置本月预算。').fontSize(14).fontColor(Theme.SECONDARY)
        Button('设置预算').fontColor(Theme.PRIMARY).backgroundColor(Theme.PAGE)
          .height(36).borderRadius(Theme.BUTTON_RADIUS)
          .onClick(() => { openRoute(RouteName.BUDGET); })
      } else if (impact.projectedRemainingCents !== undefined) {
        Text((impact.exceedsBudget ? '本次购买预计超出预算 ' : '本次购买后预计剩余 ') +
          formatCatalogPrice(Math.abs(impact.projectedRemainingCents)))
          .fontSize(14).fontColor(Theme.PRIMARY)
      }
      Text('预计支出 ' + formatCatalogPrice(impact.projectedCents))
        .fontSize(13).fontColor(Theme.SECONDARY)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding(12)
    .borderRadius(Theme.CARD_RADIUS)
    .backgroundColor(Theme.CONTENT)
  }

  @Builder
  relatedProducts(item: Product) {
    Column({ space: 12 }) {
      Text('同类商品').fontSize(17).fontWeight(FontWeight.Medium).fontColor(Theme.PRIMARY)
      if (this.relatedLoading) {
        Text('正在加载同类商品').fontSize(14).fontColor(Theme.SECONDARY)
      } else if (this.relatedFailed) {
        Row({ space: 8 }) {
          Text('同类商品加载失败').fontSize(14).fontColor(Theme.SECONDARY)
          Button('重试').fontColor(Theme.PRIMARY).backgroundColor(Theme.CONTENT)
            .height(36).borderRadius(Theme.BUTTON_RADIUS)
            .onClick(() => { this.loadRelated(item); })
        }
      } else {
        Scroll() {
          Row({ space: 12 }) {
            ForEach(this.related, (product: Product) => {
              Column() {
                CatalogProductCard({ product })
              }
              .width(128)
            }, (product: Product): string => product.id)
          }
        }
        .width('100%')
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  detail(item: Product) {
    Column() {
      Scroll() {
        Column({ space: 16 }) {
          CatalogGallery({ imageKeys: getCatalogImageKeys(item), label: item.name })
          Row({ space: 12 }) {
            Text(item.name).fontSize(26).fontWeight(FontWeight.Bold).fontColor(Theme.PRIMARY).layoutWeight(1)
            if (appContainer.favorites) {
              Button(this.saved ? '已收藏' : '收藏')
                .height(40).borderRadius(Theme.BUTTON_RADIUS).fontColor(Theme.PRIMARY)
                .backgroundColor(Theme.CONTENT).enabled(!this.saving)
                .onClick(() => { this.toggleFavorite(item); })
            }
          }
          .width('100%')
          Text(formatCatalogPrice(item.priceCents)).fontSize(22).fontColor(Theme.PRIMARY)
          if (this.favoriteFeedback) {
            Text(this.favoriteFeedback).fontSize(13).fontColor(Theme.SECONDARY)
          }
          Divider().color(Theme.DIVIDER)
          Text(item.description).fontSize(16).lineHeight(24).fontColor(Theme.SECONDARY)
          this.specificationCard(getCatalogSpecifications(item.id))
          if (item.isActive) {
            this.comparisonActions(item)
            this.quantityPicker(item)
            if (this.budget) {
              this.budgetCard(this.budget)
            } else if (this.budgetFeedback) {
              Text(this.budgetFeedback).fontSize(13).fontColor(Theme.SECONDARY)
            }
          } else {
            Text('该商品已下架').fontSize(15).fontColor(Theme.SECONDARY)
          }
          if (this.relatedLoading || this.relatedFailed || this.related.length > 0) {
            this.relatedProducts(item)
          }
        }
        .width('100%')
        .padding({ left: Theme.PAGE_MARGIN, right: Theme.PAGE_MARGIN, top: 12, bottom: 24 })
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .layoutWeight(1)
      .scrollBar(BarState.Off)

      if (item.isActive) {
        Column({ space: 8 }) {
          if (this.cartFeedback) {
            Text(this.cartFeedback).fontSize(14).fontColor(Theme.PRIMARY)
          }
          Row({ space: 8 }) {
            Text(formatCatalogPrice(lineTotal(item.priceCents, this.quantity)))
              .fontSize(19).fontWeight(FontWeight.Medium).fontColor(Theme.PRIMARY)
            Button(this.adding ? '正在加入' : !this.loggedIn ? '登录后加购' : this.added ? '继续加购' : '加入购物车')
              .layoutWeight(1)
              .height(Theme.BUTTON_HEIGHT)
              .borderRadius(Theme.BUTTON_RADIUS)
              .backgroundColor(Theme.PRIMARY)
              .enabled(!this.adding)
              .onClick(() => { this.addToCart(item); })
          }
          .width('100%')
        }
        .width('100%')
        .padding({ left: Theme.PAGE_MARGIN, right: Theme.PAGE_MARGIN, top: 12, bottom: 12 })
        .backgroundColor(Theme.CONTENT)
      }
    }
    .width('100%')
    .height('100%')
  }

  build() {
    Column() {
      if (this.product) {
        this.detail(this.product)
      } else {
        Column({ space: 12 }) {
          if (this.loading) {
            LoadingProgress().width(32).height(32).color(Theme.PRIMARY)
            Text('正在加载商品详情').fontSize(14).fontColor(Theme.SECONDARY)
          } else {
            Text(this.error).fontColor(Theme.PRIMARY)
            if (this.retryable) {
              Button('重试').height(Theme.BUTTON_HEIGHT).borderRadius(Theme.BUTTON_RADIUS)
                .backgroundColor(Theme.PRIMARY).onClick(() => { this.load(); })
            }
          }
        }
        .width('100%')
        .height('100%')
        .padding(Theme.PAGE_MARGIN)
        .justifyContent(FlexAlign.Center)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Theme.PAGE)
    .bindSheet($$this.comparisonOpen, this.comparisonSheet(), {
      height: SheetSize.MEDIUM, title: { title: '商品对比' }, backgroundColor: Theme.PAGE
    })
  }
}
