import { AccountCollectionPage } from './AccountCollectionPage';
import { RouteParams } from '../../../navigation/Routes';
import { OrderStatus } from '../../../models/Models';
import { Theme } from '../../../common/theme/Theme';
import { RouteName, appPathStack } from '../../../navigation/Routes';
import { AccountAddressesPage } from './AccountAddressesPage';
import { AccountAuthPage } from './AccountAuthPage';
import { AccountOrdersPage } from './AccountOrdersPage';
import { AccountProfilePage } from './AccountProfilePage';

export function isAccountDestination(name: string): boolean {
  return name === RouteName.RECENT || name === RouteName.OWNED || name === RouteName.COUPONS || name === RouteName.LOGIN || name === RouteName.REGISTER || name === RouteName.ORDERS ||
    name === RouteName.ADDRESSES || name === RouteName.PROFILE;
}

@Component
export struct AccountDestination {
  @Prop route: string = '';
  @State private shown: number = 0;
  @State private orderFilter?: OrderStatus = undefined;
  @State private dirty: boolean = false;

  private title(): string {
    switch (this.route) {
      case RouteName.RECENT: return '足迹';
      case RouteName.OWNED: return '我拥有的';
      case RouteName.COUPONS: return '我的优惠券';
      case RouteName.LOGIN: return '登录';
      case RouteName.REGISTER: return '注册';
      case RouteName.ORDERS: return '历史订单';
      case RouteName.ADDRESSES: return '收货地址';
      case RouteName.PROFILE: return '个人信息';
      default: return '账户';
    }
  }

  private interceptBack(): boolean {
    if (!this.dirty) { return false; }
    this.getUIContext().showAlertDialog({
      title: '放弃修改？', message: '本次编辑尚未保存。',
      primaryButton: { value: '继续编辑', action: () => {} },
      secondaryButton: {
        value: '放弃修改',
        action: () => {
          this.dirty = false;
          appPathStack.pop(true);
        }
      }
    });
    return true;
  }

  build() {
    NavDestination() {
      if (this.route === RouteName.RECENT || this.route === RouteName.OWNED || this.route === RouteName.COUPONS) {
        AccountCollectionPage({ kind: this.route, shown: this.shown })
      } else if (this.route === RouteName.LOGIN || this.route === RouteName.REGISTER) {
        AccountAuthPage({ register: this.route === RouteName.REGISTER })
      } else if (this.route === RouteName.ORDERS) {
        AccountOrdersPage({ shown: this.shown, filter: this.orderFilter })
      } else if (this.route === RouteName.ADDRESSES) {
        AccountAddressesPage({ shown: this.shown, dirty: $dirty })
      } else if (this.route === RouteName.PROFILE) {
        AccountProfilePage({ shown: this.shown, dirty: $dirty })
      }
    }
    .title(this.title())
    .backgroundColor(Theme.PAGE)
    .onReady((context: NavDestinationContext) => {
      const params = context.pathInfo.param as RouteParams | undefined;
      this.orderFilter = params?.id === 'PENDING_PAYMENT' ? OrderStatus.PENDING_PAYMENT : undefined;
    })
    .onShown(() => { this.shown++; })
    .onBackPressed(() => this.interceptBack())
  }
}
