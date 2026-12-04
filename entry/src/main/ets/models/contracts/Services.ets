import { PaymentOptions } from '../Models';
import { Category, Product, UserProfile, Address, AddressInput, CartItem, Favorite, Budget, Order, OrderItem, Pagination, ProductQuery, OrderQuery, CartLine, CartView, QuoteLine, BudgetImpact, CheckoutQuote, CategorySpend, MonthlyStats, OrderDetail, SessionSnapshot, PageResult, CheckoutSource } from '../Models';
import { Result } from './Result';

export interface AuthService {
  register(username: string, password: string, displayName: string): Promise<Result<UserProfile>>;
  login(username: string, password: string): Promise<Result<UserProfile>>;
  logout(): Promise<Result<void>>;
  getCurrentUser(): Promise<Result<UserProfile | undefined>>;
}

export interface ProfileService {
  updateDisplayName(displayName: string): Promise<Result<UserProfile>>;
}

export interface AddressService {
  list(): Promise<Result<Address[]>>;
  create(input: AddressInput): Promise<Result<Address>>;
  update(id: string, input: AddressInput): Promise<Result<Address>>;
  remove(id: string): Promise<Result<void>>;
  setDefault(id: string): Promise<Result<Address>>;
}

export interface CatalogService {
  listCategories(): Promise<Result<Category[]>>;
  listProducts(query: ProductQuery): Promise<Result<PageResult<Product>>>;
  getProduct(id: string): Promise<Result<Product>>;
}

export interface CartService {
  getCart(): Promise<Result<CartView>>;
  add(productId: string, quantity: number): Promise<Result<CartView>>;
  setQuantity(itemId: string, quantity: number): Promise<Result<CartView>>;
  setSelected(itemIds: string[], selected: boolean): Promise<Result<CartView>>;
  remove(itemIds: string[]): Promise<Result<CartView>>;
}

export interface CheckoutService {
  quote(source: CheckoutSource, addressId: string): Promise<Result<CheckoutQuote>>;
  createOrder(quoteId: string, clientRequestId: string): Promise<Result<OrderDetail>>;
}

export interface OrderService {
  listOrders(query: OrderQuery): Promise<Result<PageResult<Order>>>;
  getOrder(id: string): Promise<Result<OrderDetail>>;
  simulatePay(id: string, options?: PaymentOptions): Promise<Result<OrderDetail>>;
  cancel(id: string): Promise<Result<OrderDetail>>;
}

export interface FavoriteService {
  list(query: Pagination): Promise<Result<PageResult<Product>>>;
  contains(productId: string): Promise<Result<boolean>>;
  setFavorite(productId: string, desired: boolean): Promise<Result<boolean>>;
}

export interface BudgetService {
  getBudget(month: string): Promise<Result<Budget | undefined>>;
  setBudget(month: string, limitCents: number): Promise<Result<Budget>>;
  getImpact(month: string, projectedCents: number): Promise<Result<BudgetImpact>>;
}

export interface StatisticsService {
  getMonthlyStats(month: string): Promise<Result<MonthlyStats>>;
}

export interface SpendingReadPort {
  getMonthlySpend(month: string): Promise<Result<MonthlyStats>>;
}
