import { Theme } from '../../../common/theme/Theme';
import { RouteName, RouteParams } from '../../../navigation/Routes';
import { CatalogSearchPage } from './CatalogBrowse';
import { CatalogProductPage } from './CatalogProductPage';

export function isCatalogDestination(route: string): boolean {
  return route === RouteName.SEARCH || route === RouteName.PRODUCT_DETAIL;
}

@Component
export struct CatalogDestination {
  @Prop route: string = '';
  @State private ready: boolean = false;
  @State private productId: string = '';
  @State private shown: number = 0;

  build() {
    NavDestination() {
      if (this.route === RouteName.SEARCH) {
        CatalogSearchPage()
      } else if (this.ready) {
        CatalogProductPage({ productId: this.productId, shown: this.shown })
      }
    }
    .title(this.route === RouteName.SEARCH ? '商品搜索' : '商品详情')
    .backgroundColor(Theme.PAGE)
    .onReady((context: NavDestinationContext) => {
      const params = context.pathInfo.param as RouteParams | undefined;
      this.productId = typeof params?.id === 'string' ? params.id : '';
      this.ready = true;
    })
    .onShown(() => { this.shown++; })
  }
}
