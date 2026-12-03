import { Theme } from '../../../common/theme/Theme';
import { appContainer } from '../../../infrastructure/AppContainer';
import { Category, Product, ProductSort, SessionSnapshot } from '../../../models/Models';
import { openRoute, RouteName } from '../../../navigation/Routes';
import { CatalogProductCard } from '../components/CatalogProductCard';
import { CatalogImage } from '../components/CatalogImage';
import { CatalogRow, CatalogRowSource } from '../components/CatalogRowSource';
import { catalogSortLabel, formatCatalogPrice, parseCatalogPrice } from '../components/CatalogFormatting';
import { CatalogListState, CatalogListViewModel, CatalogLoad } from '../viewmodels/CatalogListViewModel';
import { catalogRecentViews } from '../viewmodels/CatalogRecentViews';
import { catalogSearchHistory } from '../viewmodels/CatalogSearchHistory';

@Component
struct CatalogBrowse {
  @Prop searchMode: boolean = false;
  @State private categories: Category[] = [];
  @State private categoryError: boolean = false;
  @State private categoryId: string = '';
  @State private draft: string = '';
  @State private keyword: string = '';
  @State private searchError: string = '';
  @State private sort: ProductSort = ProductSort.DEFAULT;
  @State private filtersOpen: boolean = false;
  @State private minimum: string = '';
  @State private maximum: string = '';
  @State private minCents: number | undefined = undefined;
  @State private maxCents: number | undefined = undefined;
  @State private priceError: string = '';
  @State private refreshing: boolean = false;
  @State private recent: Product[] = [];
  @State private searchHistory: string[] = [];
  @State private result: CatalogListState = { items: [], page: 0, hasMore: false, loading: CatalogLoad.IDLE, error: '' };
  private readonly rows: CatalogRowSource = new CatalogRowSource();
  private readonly listScroller: Scroller = new Scroller();
  private readonly model: CatalogListViewModel = new CatalogListViewModel((state: CatalogListState) => {
    if (this.result.items !== state.items) {
      this.rows.replace(state.items);
    }
    this.result = state;
    this.refreshing = state.loading === CatalogLoad.REFRESH;
  });
  private readonly onRecent = (items: Product[]): void => { this.recent = items; };
  private historySession: SessionSnapshot = appContainer.session.current();
  private historyRevision: number = 0;

  aboutToAppear(): void {
    this.loadCategories();
    if (this.searchMode) {
      this.updateSearchHistory(() => catalogSearchHistory.current());
    } else {
      catalogRecentViews.subscribe(this.onRecent);
    }
    this.applyQuery(false);
  }

  aboutToDisappear(): void {
    this.historyRevision++;
    this.model.cancel();
    if (!this.searchMode) {
      catalogRecentViews.unsubscribe(this.onRecent);
    }
  }

  private async loadCategories(): Promise<void> {
    this.categoryError = false;
    const service = appContainer.catalog;
    if (!service) {
      this.categoryError = true;
      return;
    }
    try {
      const response = await service.listCategories();
      if (response.ok === true) {
        this.categories = response.value;
      } else {
        this.categoryError = true;
      }
    } catch (error) {
      this.categoryError = true;
    }
  }

  private applyQuery(scrollToTop: boolean = true): void {
    if (this.searchMode && !this.keyword) {
      return;
    }
    if (scrollToTop) {
      this.listScroller.scrollEdge(Edge.Top);
    }
    this.model.setQuery(this.categoryId, this.keyword, this.sort, this.minCents, this.maxCents);
  }

  private submitSearch(): void {
    const text = this.draft.trim();
    if (!text || text.length > 100) {
      this.searchError = !text ? '请输入商品名称或关键词。' : '关键词最多输入 100 字。';
      return;
    }
    this.searchError = '';
    this.keyword = text;
    this.draft = text;
    this.updateSearchHistory(() => catalogSearchHistory.record(text));
    this.applyQuery();
  }

  private editSearch(value: string): void {
    this.draft = value;
    this.searchError = '';
    if (!value.trim() && this.keyword) {
      this.keyword = '';
      this.updateSearchHistory(() => catalogSearchHistory.current());
      this.model.reset();
    }
  }

  private async updateSearchHistory(read: () => Promise<string[]>): Promise<void> {
    if (!appContainer.session.isCurrent(this.historySession)) {
      this.searchHistory = [];
      this.historySession = appContainer.session.current();
    }
    const session = this.historySession;
    const revision = ++this.historyRevision;
    const history = await read();
    if (revision === this.historyRevision && appContainer.session.isCurrent(session)) {
      this.searchHistory = history;
    }
  }

  private selectCategory(id: string): void {
    if (this.categoryId !== id) {
      this.categoryId = id;
      this.applyQuery();
    }
  }

  private applyPrices(): void {
    const min = parseCatalogPrice(this.minimum);
    const max = parseCatalogPrice(this.maximum);
    if ((min !== undefined && Number.isNaN(min)) || (max !== undefined && Number.isNaN(max))) {
      this.priceError = '请输入非负价格，最多保留两位小数。';
      return;
    }
    if (min !== undefined && max !== undefined && min > max) {
      this.priceError = '最低价格不能高于最高价格。';
      return;
    }
    this.minCents = min;
    this.maxCents = max;
    this.priceError = '';
    this.filtersOpen = false;
    this.applyQuery();
  }

  private resetPrices(): void {
    this.minimum = '';
    this.maximum = '';
    this.minCents = undefined;
    this.maxCents = undefined;
    this.priceError = '';
    this.applyQuery();
  }

  private clearConditions(): void {
    this.categoryId = '';
    this.sort = ProductSort.DEFAULT;
    this.resetPrices();
  }

  private priceLabel(): string {
    if (this.minCents !== undefined && this.maxCents !== undefined) {
      return formatCatalogPrice(this.minCents) + ' – ' + formatCatalogPrice(this.maxCents);
    }
    if (this.minCents !== undefined) {
      return formatCatalogPrice(this.minCents) + ' 起';
    }
    return this.maxCents !== undefined ? formatCatalogPrice(this.maxCents) + ' 以内' : '价格筛选';
  }

  @Builder
  categoryTab(title: string, id: string) {
    Button(title)
      .fontSize(14)
      .height(36)
      .borderRadius(Theme.BUTTON_RADIUS)
      .fontColor(this.categoryId === id ? Theme.CONTENT : Theme.PRIMARY)
      .backgroundColor(this.categoryId === id ? Theme.PRIMARY : Theme.CONTENT)
      .onClick(() => { this.selectCategory(id); })
  }

  @Builder
  filterAction(title: string, action: () => void) {
    Button(title)
      .fontSize(13)
      .height(36)
      .borderRadius(Theme.BUTTON_RADIUS)
      .backgroundColor(Theme.CONTENT)
      .fontColor(Theme.PRIMARY)
      .onClick(action)
  }

  @Builder
  header() {
    Column({ space: 12 }) {
      if (this.searchMode) {
        Row({ space: 8 }) {
          TextInput({ text: this.draft, placeholder: '输入商品名称或关键词' })
            .layoutWeight(1)
            .height(Theme.BUTTON_HEIGHT)
            .maxLength(103)
            .backgroundColor(Theme.CONTENT)
            .enterKeyType(EnterKeyType.Search)
            .onChange((value: string) => { this.editSearch(value); })
            .onSubmit(() => { this.submitSearch(); })
          Button('搜索')
            .height(Theme.BUTTON_HEIGHT)
            .borderRadius(Theme.BUTTON_RADIUS)
            .backgroundColor(Theme.PRIMARY)
            .onClick(() => { this.submitSearch(); })
        }
        .width('100%')
        if (this.searchError) {
          Text(this.searchError).fontSize(13).fontColor(Theme.SECONDARY)
        }
      } else {
        Text('HarmonyMall.')
          .fontSize(32)
          .fontWeight(FontWeight.Bold)
          .fontColor(Theme.PRIMARY)
        Button('搜索商品')
          .width('100%')
          .height(Theme.BUTTON_HEIGHT)
          .borderRadius(Theme.BUTTON_RADIUS)
          .backgroundColor(Theme.CONTENT)
          .fontColor(Theme.PRIMARY)
          .onClick(() => { openRoute(RouteName.SEARCH); })
      }
      Scroll() {
        Row({ space: 8 }) {
          this.categoryTab('全部', '')
          ForEach(this.categories, (category: Category) => {
            this.categoryTab(category.name, category.id)
          }, (category: Category): string => category.id)
        }
      }
      .width('100%')
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)

      if (this.categoryError) {
        Row({ space: 8 }) {
          Text('分类加载失败').fontSize(13).fontColor(Theme.SECONDARY)
          this.filterAction('重试', () => { this.loadCategories(); })
        }
      }

      Row({ space: 8 }) {
        Select([{ value: '默认排序' }, { value: '价格从低到高' }, { value: '价格从高到低' }])
          .selected(this.sort === ProductSort.PRICE_ASC ? 1 : this.sort === ProductSort.PRICE_DESC ? 2 : 0)
          .value(catalogSortLabel(this.sort))
          .onSelect((index: number) => {
            this.sort = index === 1 ? ProductSort.PRICE_ASC : index === 2 ? ProductSort.PRICE_DESC : ProductSort.DEFAULT;
            this.applyQuery();
          })
        this.filterAction(this.priceLabel(), () => {
          this.filtersOpen = !this.filtersOpen;
          this.priceError = '';
        })
      }
      .width('100%')
      if (this.filtersOpen) {
        this.priceFields()
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({ left: Theme.PAGE_MARGIN, right: Theme.PAGE_MARGIN, top: 16, bottom: 12 })
  }

  @Builder
  priceFields() {
    Column({ space: 8 }) {
      Row({ space: 8 }) {
        TextInput({ text: this.minimum, placeholder: '最低价（元）' })
          .type(InputType.NUMBER_DECIMAL)
          .maxLength(18)
          .layoutWeight(1)
          .onChange((value: string) => { this.minimum = value; this.priceError = ''; })
        TextInput({ text: this.maximum, placeholder: '最高价（元）' })
          .type(InputType.NUMBER_DECIMAL)
          .maxLength(18)
          .layoutWeight(1)
          .onChange((value: string) => { this.maximum = value; this.priceError = ''; })
      }
      if (this.priceError) {
        Text(this.priceError).fontSize(13).fontColor(Theme.PRIMARY)
      }
      Row({ space: 8 }) {
        this.filterAction('清除价格', () => {
          this.resetPrices();
          this.filtersOpen = false;
        })
        Button('应用筛选')
          .height(36)
          .borderRadius(Theme.BUTTON_RADIUS)
          .backgroundColor(Theme.PRIMARY)
          .onClick(() => { this.applyPrices(); })
      }
      .width('100%')
      .justifyContent(FlexAlign.End)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding(12)
    .borderRadius(Theme.CARD_RADIUS)
    .backgroundColor(Theme.CONTENT)
  }

  @Builder
  recentView() {
    Column({ space: 8 }) {
      Row() {
        Text('最近浏览').fontSize(17).fontWeight(FontWeight.Medium).fontColor(Theme.PRIMARY)
        Blank()
        this.filterAction('清空记录', () => { catalogRecentViews.clear(); })
      }
      .width('100%')
      Scroll() {
        Row({ space: 12 }) {
          ForEach(this.recent, (item: Product) => {
            Column({ space: 4 }) {
              CatalogImage({ imageKey: item.imageKey, label: item.name })
              Text(item.name).fontSize(12).fontColor(Theme.PRIMARY)
                .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .width(96)
            .alignItems(HorizontalAlign.Start)
            .onClick(() => { openRoute(RouteName.PRODUCT_DETAIL, { id: item.id }); })
          }, (item: Product): string => item.id)
        }
      }
      .width('100%')
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
    }
    .width('100%')
  }

  @Builder
  searchHistoryView() {
    Column({ space: 8 }) {
      Row() {
        Text('搜索历史').fontSize(17).fontWeight(FontWeight.Medium).fontColor(Theme.PRIMARY)
        Blank()
        this.filterAction('清空搜索历史', () => {
          this.searchHistory = [];
          this.updateSearchHistory(() => catalogSearchHistory.clear());
        })
      }
      .width('100%')
      Scroll() {
        Row({ space: 8 }) {
          ForEach(this.searchHistory, (term: string) => {
            Button({ type: ButtonType.Normal }) {
              Text(term)
                .fontSize(14)
                .fontColor(Theme.PRIMARY)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .height(36)
            .constraintSize({ maxWidth: 192 })
            .padding({ left: 12, right: 12 })
            .borderRadius(Theme.BUTTON_RADIUS)
            .backgroundColor(Theme.CONTENT)
            .onClick(() => {
              this.draft = term;
              this.submitSearch();
            })
          }, (term: string): string => term)
        }
      }
      .width('100%')
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
    }
    .width('100%')
  }

  @Builder
  listStatus() {
    Column({ space: 8 }) {
      if (this.result.loading === CatalogLoad.INITIAL || this.result.loading === CatalogLoad.MORE) {
        LoadingProgress().width(24).height(24).color(Theme.PRIMARY)
        Text(this.result.loading === CatalogLoad.MORE ? '正在加载更多商品' : '正在加载商品')
          .fontSize(14).fontColor(Theme.SECONDARY)
      } else if (this.result.error) {
        Text(this.result.error).fontSize(14).fontColor(Theme.SECONDARY)
        this.filterAction('重试', () => { this.model.retry(); })
      } else if (this.searchMode && !this.keyword) {
        if (!this.searchHistory.length || this.draft.trim()) {
          Text('输入关键词查找商品').fontSize(14).fontColor(Theme.SECONDARY)
        }
      } else if (this.result.loading === CatalogLoad.IDLE && !this.result.items.length) {
        Text(this.searchMode ? '未找到符合条件的商品' : '当前没有符合条件的商品')
          .fontSize(14).fontColor(Theme.SECONDARY)
        if (this.categoryId || this.minCents !== undefined || this.maxCents !== undefined) {
          this.filterAction('清除筛选', () => { this.clearConditions(); })
        }
      } else if (this.result.loading === CatalogLoad.IDLE && this.result.hasMore) {
        this.filterAction('加载更多', () => { this.model.loadMore(); })
      } else if (this.result.loading === CatalogLoad.IDLE) {
        Text('已浏览全部商品').fontSize(13).fontColor(Theme.SECONDARY)
      }
    }
    .width('100%')
    .padding({ top: 16, bottom: 24 })
  }

  build() {
    Column() {
      this.header()
      Refresh({ refreshing: $$this.refreshing }) {
        List({ space: 16, scroller: this.listScroller }) {
          if (!this.searchMode && this.recent.length > 0 && !this.categoryId &&
            this.sort === ProductSort.DEFAULT && this.minCents === undefined && this.maxCents === undefined) {
            ListItem() {
              this.recentView()
            }
          }
          if (this.searchMode && this.keyword) {
            ListItem() {
              Text('“' + this.keyword + '”的搜索结果')
                .fontSize(16).fontWeight(FontWeight.Medium).fontColor(Theme.PRIMARY)
            }
          }
          if (this.searchMode && !this.draft.trim() && this.searchHistory.length > 0) {
            ListItem() {
              this.searchHistoryView()
            }
          }
          LazyForEach(this.rows, (row: CatalogRow) => {
            ListItem() {
              Row({ space: 12 }) {
                Column() { CatalogProductCard({ product: row.left, keyword: this.keyword }) }.layoutWeight(1)
                if (row.right) {
                  Column() { CatalogProductCard({ product: row.right, keyword: this.keyword }) }.layoutWeight(1)
                } else {
                  Blank().layoutWeight(1)
                }
              }
              .width('100%')
              .alignItems(VerticalAlign.Top)
            }
          }, (row: CatalogRow): string => row.left.id + '-' + (row.right?.id ?? ''))
          ListItem() {
            this.listStatus()
          }
        }
        .width('100%')
        .height('100%')
        .padding({ left: Theme.PAGE_MARGIN, right: Theme.PAGE_MARGIN })
        .onReachEnd(() => { this.model.loadMore(); })
      }
      .width('100%')
      .layoutWeight(1)
      .onRefreshing(() => {
        this.loadCategories();
        if (this.searchMode && !this.keyword) {
          this.refreshing = false;
        } else {
          this.model.refresh();
        }
      })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Theme.PAGE)
    .onVisibleAreaChange([0, 0.5], (visible: boolean) => {
      if (visible) {
        if (this.searchMode) {
          this.updateSearchHistory(() => catalogSearchHistory.current());
        } else {
          catalogRecentViews.refresh();
        }
      }
    })
  }
}

@Component
export struct CatalogHome {
  build() {
    CatalogBrowse()
  }
}

@Component
export struct CatalogSearchPage {
  build() {
    CatalogBrowse({ searchMode: true })
  }
}
