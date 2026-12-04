export enum OrderStatus { PENDING_PAYMENT = 'PENDING_PAYMENT', PAID = 'PAID', CANCELLED = 'CANCELLED' }
export enum ProductSort { DEFAULT = 'DEFAULT', PRICE_ASC = 'PRICE_ASC', PRICE_DESC = 'PRICE_DESC' }

export interface Category {
  id: string;
  name: string;
  sortOrder: number;
}

export interface Product {
  id: string;
  categoryId: string;
  name: string;
  description: string;
  priceCents: number;
  imageKey: string;
  isActive: boolean;
  sortOrder: number;
  updatedAt: number;
}

export interface UserProfile {
  id: string;
  username: string;
  displayName: string;
  createdAt: number;
  updatedAt: number;
}

export interface Address {
  id: string;
  userId: string;
  recipient: string;
  phone: string;
  region: string;
  detail: string;
  isDefault: boolean;
  createdAt: number;
  updatedAt: number;
}

export interface AddressInput {
  recipient: string;
  phone: string;
  region: string;
  detail: string;
  isDefault: boolean;
}

export interface CartItem {
  id: string;
  userId: string;
  productId: string;
  quantity: number;
  selected: boolean;
  createdAt: number;
  updatedAt: number;
}

export interface Favorite {
  userId: string;
  productId: string;
  createdAt: number;
}

export interface Budget {
  userId: string;
  month: string;
  limitCents: number;
  updatedAt: number;
}

export interface Order {
  id: string;
  userId: string;
  status: OrderStatus;
  totalCents: number;
  recipientSnapshot: string;
  phoneSnapshot: string;
  regionSnapshot: string;
  detailSnapshot: string;
  clientRequestId: string;
  createdAt: number;
  paidAt?: number;
  cancelledAt?: number;
}

export interface OrderItem {
  id: string;
  orderId: string;
  productId: string;
  productNameSnapshot: string;
  categoryIdSnapshot: string;
  categoryNameSnapshot: string;
  imageKeySnapshot: string;
  unitPriceCents: number;
  quantity: number;
  lineTotalCents: number;
}

export interface Pagination {
  page: number;
  pageSize: number;
}

export interface ProductQuery {
  categoryId?: string;
  keyword?: string;
  minPriceCents?: number;
  maxPriceCents?: number;
  sort: ProductSort;
  page: number;
  pageSize: number;
}

export interface OrderQuery {
  status?: OrderStatus;
  page: number;
  pageSize: number;
}

export interface PageResult<T> {
  items: T[];
  page: number;
  pageSize: number;
  hasMore: boolean;
}

export interface CartLine {
  item: CartItem;
  product: Product;
  available: boolean;
}

export interface CartView {
  items: CartLine[];
  selectedTotalCents: number;
  selectedQuantity: number;
}

export interface QuoteLine {
  cartItemId?: string;
  productId: string;
  quantity: number;
  name: string;
  categoryId: string;
  categoryName: string;
  imageKey: string;
  unitPriceCents: number;
  lineTotalCents: number;
}

export interface BudgetImpact {
  month: string;
  limitCents?: number;
  spentCents: number;
  remainingCents?: number;
  projectedCents: number;
  projectedRemainingCents?: number;
  exceedsBudget: boolean;
}

export interface CheckoutQuote {
  quoteId: string;
  expiresAt: number;
  lines: QuoteLine[];
  totalCents: number;
  address: Address;
  budget?: BudgetImpact;
}

export interface CategorySpend {
  categoryId: string;
  categoryName: string;
  amountCents: number;
}

export interface MonthlyStats {
  month: string;
  totalCents: number;
  paidOrderCount: number;
  categories: CategorySpend[];
}

export interface OrderDetail {
  order: Order;
  items: OrderItem[];
}

export interface SessionSnapshot {
  userId?: string;
  generation: number;
}

export interface CartCheckoutSource { kind: 'CART'; cartItemIds: string[]; }
export interface DirectCheckoutSource { kind: 'DIRECT'; productId: string; quantity: number; }
export type CheckoutSource = CartCheckoutSource | DirectCheckoutSource;

export interface PaymentOptions { method: string; couponId?: string; }
