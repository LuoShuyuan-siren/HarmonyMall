import { AccountHome } from '../features/account/pages/AccountHome';
import { AccountDestination, isAccountDestination } from '../features/account/pages/AccountDestination';
import { registerAccountServices } from '../features/account/services/AccountServices';
import { CatalogHome } from '../features/catalog/pages/CatalogBrowse';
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
  @State ready: boolean = false;
  @State failed: boolean = false;

  aboutToAppear(): void { this.initialize(); }

  private async initialize(): Promise<void> {
    this.failed = false;
    this.ready = false;
    try {
      await appContainer.database.initialize(this.getUIContext().getHostContext() as common.UIAbilityContext);
      await appContainer.preferences.initialize(this.getUIContext().getHostContext() as common.UIAbilityContext);
      await registerCatalogServices(appContainer, this.getUIContext().getHostContext() as common.UIAbilityContext);
      registerAccountServices(appContainer);
      registerShoppingServices();
      this.ready = true;
    } catch (error) { this.failed = true; }
  }

  @Builder
  destination(name: string) {
    if (isAccountDestination(name)) {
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
      if (this.ready) {
        Tabs({ barPosition: BarPosition.End }) {
          TabContent() { this.section('HarmonyMall.', 'Less, but better. 商品内容待接入。') }.tabBar('首页')
          TabContent() { CartPage() }.tabBar('购物车')
          TabContent() { this.section('消费', '预算及消费统计模块待接入。') }.tabBar('消费')
          TabContent() { this.section('我的', '账户模块待接入。') }.tabBar('我的')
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
