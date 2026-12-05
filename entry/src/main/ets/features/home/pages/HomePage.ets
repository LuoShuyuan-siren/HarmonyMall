import { ApplicationStateChangeCallback, common } from '@kit.AbilityKit';
import { uiObserver } from '@kit.ArkUI';
import { Theme } from '../../../common/theme/Theme';
import { appContainer } from '../../../infrastructure/AppContainer';
import { appPathStack, openRoute, RouteName } from '../../../navigation/Routes';
import { CatalogHome } from '../../catalog/pages/CatalogBrowse';
import { HomeViewModel } from '../viewmodels/HomeViewModel';
import { HomeBannerCarousel } from '../components/HomeBannerCarousel';
import { HomeCategoryStrip } from '../components/HomeCategoryStrip';
import { HomeRankingSection } from '../components/HomeRankingSection';
import { HomeRecommendSection } from '../components/HomeRecommendSection';
import { FloatingCustomerService } from '../components/FloatingCustomerService';

enum HomeSection { HOME, ALL_PRODUCTS }

@Component
export struct HomePage {
  @Prop @Watch('syncActivity') active: boolean = true;
  @State private section: HomeSection = HomeSection.HOME;
  @State private browseCreated: boolean = false;
  @State private visible: boolean = false;
  @State private foreground: boolean = true;
  @State private contentActive: boolean = false;
  @State private viewModel: HomeViewModel = new HomeViewModel(appContainer.catalog);
  private homeScroller: Scroller = new Scroller();
  private application?: common.ApplicationContext;
  private mounted: boolean = false;
  private readonly navigationChanged = (info: uiObserver.NavDestinationInfo): void => { this.syncActivity(); };
  private readonly applicationChanged: ApplicationStateChangeCallback = {
    onApplicationForeground: (): void => { this.foreground = true; this.syncActivity(); },
    onApplicationBackground: (): void => { this.foreground = false; this.syncActivity(); }
  };

  aboutToAppear(): void {
    this.mounted = true;
    this.getUIContext().getUIObserver().on('navDestinationUpdate', this.navigationChanged);
    this.application = this.getUIContext().getHostContext()?.getApplicationContext();
    this.application?.on('applicationStateChange', this.applicationChanged);
  }

  aboutToDisappear(): void {
    this.mounted = false;
    this.contentActive = false;
    this.viewModel.suspend();
    this.getUIContext().getUIObserver().off('navDestinationUpdate', this.navigationChanged);
    this.application?.off('applicationStateChange', this.applicationChanged);
  }

  private syncActivity(): void {
    const next: boolean = this.mounted && this.active && this.visible && this.foreground &&
      appPathStack.size() === 0 && this.section !== HomeSection.ALL_PRODUCTS;
    if (next === this.contentActive) { return; }
    this.contentActive = next;
    if (next) { this.viewModel.activate(); }
    else { this.viewModel.suspend(); }
  }

  private selectSection(section: HomeSection): void {
    if (section === this.section) { this.homeScroller.scrollEdge(Edge.Top); return; }
    this.section = section;
    if (section === HomeSection.ALL_PRODUCTS) { this.browseCreated = true; }
    this.syncActivity();
  }

  private selectCategory(id: string): void {
    this.section = HomeSection.HOME;
    this.syncActivity();
    this.viewModel.selectCategory(id);
    this.homeScroller.scrollToIndex(3, true, ScrollAlign.START);
  }

  @Builder
  navigationItem(title: string, section: HomeSection) {
    Button({ type: ButtonType.Normal }) {
      Column({ space: 8 }) {
        Text(title).fontSize(16).fontColor(this.section === section ? Theme.PRIMARY : Theme.SECONDARY)
          .fontWeight(this.section === section ? FontWeight.Bold : FontWeight.Regular)
        Divider().color(this.section === section ? Theme.PRIMARY : Theme.CONTENT).strokeWidth(2)
      }
    }.layoutWeight(1).padding({ top: 12 }).backgroundColor(Theme.CONTENT)
      .onClick(() => { this.selectSection(section); })
  }

  @Builder
  header() {
    Column({ space: 8 }) {
      Row({ space: 12 }) {
        Image($r('app.media.jianwu_icon')).width(40).height(40).objectFit(ImageFit.Contain).accessibilityText('简物品牌图标')
        Column({ space: 4 }) {
          Text('简物 · JIANWU').fontSize(22).fontWeight(FontWeight.Medium).fontColor(Theme.PRIMARY)
          Text('Less, but better.').fontSize(12).fontColor(Theme.SECONDARY)
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        Button('搜索').fontSize(14).fontColor(Theme.PRIMARY).backgroundColor(Theme.PAGE)
          .onClick(() => { openRoute(RouteName.SEARCH); })
      }.width('100%').padding({ left: Theme.PAGE_MARGIN, right: Theme.PAGE_MARGIN, top: 12 })
      Row({ space: 16 }) {
        this.navigationItem('首页', HomeSection.HOME)
        this.navigationItem('全部商品', HomeSection.ALL_PRODUCTS)
      }.width('100%').padding({ left: Theme.PAGE_MARGIN, right: Theme.PAGE_MARGIN })
    }.width('100%').backgroundColor(Theme.CONTENT)
  }

  @Builder
  feed() {
    List({ space: 24, scroller: this.homeScroller }) {
      ListItem() {
        Column({ space: 12 }) {
          HomeBannerCarousel({ activities: this.viewModel.activities, active: this.contentActive,
            onSelect: (id: string) => { this.selectCategory(id); } })
          if (this.viewModel.loading) { Text('正在挑选日常好物…').fontSize(13).fontColor(Theme.SECONDARY) }
          if (this.viewModel.error.length > 0) {
            Text(this.viewModel.error).fontColor(Theme.SECONDARY)
            Button('重新加载首页').backgroundColor(Theme.PRIMARY).onClick(() => { this.viewModel.load(); })
          }
        }.width('100%')
      }
      ListItem() {
        HomeCategoryStrip({ categories: this.viewModel.categories, selectedId: this.viewModel.selectedCategoryId,
          onSelect: (id: string) => { this.selectCategory(id); } })
      }
      ListItem() {
        HomeRankingSection({ products: this.viewModel.ranking,
          onMore: () => { this.selectSection(HomeSection.ALL_PRODUCTS); } })
      }
      ListItem() { HomeRecommendSection({ viewModel: this.viewModel }) }
    }.width('100%').height('100%').scrollBar(BarState.Off)
  }

  build() {
    Column() {
      this.header()
      Stack({ alignContent: Alignment.BottomEnd }) {
        // The support shortcut floats over the feed without reserving a blank footer.
        Column() { this.feed() }.width('100%').height('100%')
          .visibility(this.section === HomeSection.ALL_PRODUCTS ? Visibility.None : Visibility.Visible)
        if (this.browseCreated) {
          // Keep the existing browser mounted so its search, price and sort state survive top-navigation changes.
          Column() { CatalogHome({ showBrowseHeader: false }) }.width('100%').height('100%')
            .visibility(this.section === HomeSection.ALL_PRODUCTS ? Visibility.Visible : Visibility.None)
        }
        if (this.section !== HomeSection.ALL_PRODUCTS) {
          FloatingCustomerService().margin({ right: 12, bottom: 16 })
        }
      }.width('100%').layoutWeight(1)
    }.width('100%').height('100%').backgroundColor(Theme.PAGE)
      .onVisibleAreaChange([0, 1], (visible: boolean) => { this.visible = visible; this.syncActivity(); })
  }
}
