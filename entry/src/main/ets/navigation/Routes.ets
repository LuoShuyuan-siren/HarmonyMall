export enum RouteName {
  AFTER_SALES = 'afterSales', SUPPORT = 'support',
  RECENT = 'recent', OWNED = 'owned', COUPONS = 'coupons',
  PRODUCT_DETAIL = 'productDetail', SEARCH = 'search', CHECKOUT = 'checkout',
  ORDER_DETAIL = 'orderDetail', ORDERS = 'orders', LOGIN = 'login',
  REGISTER = 'register', ADDRESSES = 'addresses', PROFILE = 'profile',
  FAVORITES = 'favorites', BUDGET = 'budget'
}
export interface RouteParams { id?: string; }
export const appPathStack: NavPathStack = new NavPathStack();
export function openRoute(name: RouteName, params: RouteParams = {}): void {
  appPathStack.pushPath({ name: name, param: params });
}
