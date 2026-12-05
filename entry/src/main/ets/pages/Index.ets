import { ExtrasModule } from '../features/extras/ExtrasModule';
import { StatisticsPage } from '../features/extras/pages/StatisticsPage';
import { FavoritesPage } from '../features/extras/pages/FavoritesPage';
import { BudgetPage } from '../features/extras/pages/BudgetPage';
import { AccountHome } from '../features/account/pages/AccountHome';
import { AccountDestination, isAccountDestination } from '../features/account/pages/AccountDestination';
import { registerAccountServices } from '../features/account/services/AccountServices';
import { HomePage } from '../features/home/pages/HomePage';
import { CatalogDestination, isCatalogDestination } from '../features/catalog/pages/CatalogDestination';
import { registerCatalogServices } from '../features/catalog/services/CatalogServices';
import { common } from '@kit.AbilityKit';
import { Theme } from '../common/theme/Theme';
import { appContainer } from '../infrastructure/AppContainer';
import { appPathStack, RouteName, openRoute } from '../navigation/Routes';
import { CartPage } from '../features/shopping/pages/CartPage';
import { CheckoutPage } from '../features/shopping/pages/CheckoutPage';
import { OrderDetailPage } from '../features/shopping/pages/OrderDetailPage';
import { registerShoppingServices } from '../features/shopping/services/ShoppingServices';

@Entry
@Component
struct Index {
  @State extras: ExtrasModule = new ExtrasModule(appContainer.database, appContainer.session);
  @State cartShown: number = 0;
  @State homeActive: boolean = true;
  @State splashVisible: boolean = true;
  private splashTimer: number = -1;
  @State ready: boolean = false;
  @State failed: boolean = false;

  private sessionChanged: () => void = () => { this.extras.synchronizeSession(); };
  aboutToAppear(): void {
    this.splashVisible = true;
    this.splashTimer = setTimeout(() => { this.splashVisible = false; }, 900);
    appContainer.session.subscribe(this.sessionChanged); this.initialize(); }
  aboutToDisappear(): void { clearTimeout(this.splashTimer); appContainer.session.unsubscribe(this.sessionChanged); }

  private async initialize(): Promise<void> {
    this.getUIContext().getFont().registerFont({ familyName: Theme.FONT_FAMILY, familySrc: $rawfile('fonts/SmileySans-Oblique.ttf') });
    const fontContext = this.getUIContext().getHostContext() as common.UIAbilityContext;
    fontContext.getApplicationContext().setFont(Theme.FONT_FAMILY);
    this.failed = false;
    this.ready = false;
    try {
      await appContainer.database.initialize(this.getUIContext().getHostContext() as common.UIAbilityContext);
      await appContainer.preferences.initialize(this.getUIContext().getHostContext() as common.UIAbilityContext);
      await registerCatalogServices(appContainer, this.getUIContext().getHostContext() as common.UIAbilityContext);
      registerAccountServices(appContainer);
      registerShoppingServices();
      this.extras = new ExtrasModule(appContainer.database, appContainer.session, appContainer.spending);
      appContainer.favorites = this.extras.favorites;
      appContainer.budget = this.extras.budget;
      appContainer.statistics = this.extras.statistics;
      this.ready = true;
    } catch (error) { this.failed = true; }
  }

  @Builder
  destination(name: string) {
    if (name === RouteName.FAVORITES) {
      NavDestination() {
        FavoritesPage({ viewModel: this.extras.favoritesViewModel,
          resolveImage: (key: string): Resource | undefined => /^[a-z0-9_]+$/.test(key) ? $rawfile('catalog/' + key + '.jpg') : undefined,
          onBack: () => { appPathStack.pop(); },
          onProduct: (id: string) => { openRoute(RouteName.PRODUCT_DETAIL, { id: id }); } })
      }.hideTitleBar(true).onShown(() => { this.extras.favoritesViewModel.load(); })
    } else if (name === RouteName.BUDGET) {
      NavDestination() {
        BudgetPage({ viewModel: this.extras.budgetViewModel, onBack: () => { appPathStack.pop(); } })
      }.hideTitleBar(true).onShown(() => { this.extras.budgetViewModel.load(); })
    } else if (isAccountDestination(name)) {
      AccountDestination({ route: name })
    } else if (isCatalogDestination(name)) {
      CatalogDestination({ route: name })
    } else if (name === RouteName.CHECKOUT) {
      NavDestination() {
        CheckoutPage()
      }.title('确认订单')
    } else if (name === RouteName.ORDER_DETAIL) {
      NavDestination() {
        OrderDetailPage()
      }.title('订单详情')
    } else {
    NavDestination() {
      Column({ space: 24 }) {
        Text('页面待接入').fontSize(24).fontColor(Theme.PRIMARY)
        Text('功能模块完成后将在此展示内容。').fontColor(Theme.SECONDARY)
      }.padding(Theme.PAGE_MARGIN).width('100%').height('100%')
      .justifyContent(FlexAlign.Center).backgroundColor(Theme.PAGE)
    }.title(this.routeTitle(name))
    }
  }

  private routeTitle(name: string): string {
    switch (name) {
      case RouteName.PRODUCT_DETAIL: return '商品详情';
      case RouteName.SEARCH: return '搜索';
      case RouteName.CHECKOUT: return '确认订单';
      case RouteName.ORDER_DETAIL: return '订单详情';
      case RouteName.ORDERS: return '历史订单';
      case RouteName.LOGIN: return '登录';
      case RouteName.REGISTER: return '注册';
      case RouteName.ADDRESSES: return '收货地址';
      case RouteName.PROFILE: return '个人信息';
      case RouteName.FAVORITES: return '我的收藏';
      case RouteName.BUDGET: return '月度预算';
      default: return '页面';
    }
  }

  @Builder
  section(title: string, description: string) {
    Column({ space: 24 }) {
      Text(title).fontSize(28).fontWeight(FontWeight.Medium).fontColor(Theme.PRIMARY)
      Text(description).fontSize(16).fontColor(Theme.SECONDARY)
      if (title === '我的') {
        Button('登录').backgroundColor(Theme.PRIMARY).onClick(() => { openRoute(RouteName.LOGIN); })
        Button('历史订单').backgroundColor(Theme.PRIMARY).onClick(() => { openRoute(RouteName.ORDERS); })
      }
    }.alignItems(HorizontalAlign.Start).padding(Theme.PAGE_MARGIN)
    .width('100%').height('100%').backgroundColor(Theme.PAGE)
  }

  build() {
    Navigation(appPathStack) {
      if (this.splashVisible) {
        Column({ space: 24 }) {
          Image($r('app.media.jianwu_icon')).width(200).height(200).objectFit(ImageFit.Contain)
            .accessibilityText('简物应用图标')
          Text('Less, but better.').fontSize(16).fontColor(Theme.SECONDARY)
        }.width('100%').height('100%').justifyContent(FlexAlign.Center).backgroundColor(Theme.PAGE)
      } else if (this.ready) {
        Tabs({ barPosition: BarPosition.End }) {
          TabContent() { HomePage({ active: this.homeActive }) }.tabBar('首页')
            .onWillShow(() => { this.homeActive = true; }).onWillHide(() => { this.homeActive = false; })
          TabContent() { CartPage({ shown: this.cartShown }) }.tabBar('购物车').onWillShow(() => { this.cartShown++; })
          TabContent() { StatisticsPage({ viewModel: this.extras.statisticsViewModel, showBack: false }) }.tabBar('消费').onWillShow(() => { this.extras.synchronizeSession(); this.extras.statisticsViewModel.load(); })
          TabContent() { AccountHome() }.tabBar('我的')
        }.barMode(BarMode.Fixed).barBackgroundColor(Theme.CONTENT)
      } else {
        Column({ space: 24 }) {
          if (this.failed) {
            Text('本地数据初始化失败').fontColor(Theme.PRIMARY)
            Text('请重试；如仍失败，请联系组长。').fontColor(Theme.SECONDARY)
            Button('重试').height(Theme.BUTTON_HEIGHT).borderRadius(Theme.BUTTON_RADIUS)
              .backgroundColor(Theme.PRIMARY).onClick(() => { this.initialize(); })
          } else {
            LoadingProgress().width(32).height(32).color(Theme.PRIMARY)
            Text('正在准备本地数据').fontColor(Theme.SECONDARY)
          }
        }.width('100%').height('100%').justifyContent(FlexAlign.Center).padding(Theme.PAGE_MARGIN)
      }
    }.mode(NavigationMode.Stack).hideTitleBar(true).navDestination(this.destination)
    .backgroundColor(Theme.PAGE)
  }
}
