import { AppPreferences } from './preferences/AppPreferences';
import { Database } from './database/Database';
import { SessionContext } from './SessionContext';
import { AuthService, ProfileService, AddressService, CatalogService, CartService,
  CheckoutService, OrderService, FavoriteService, BudgetService, StatisticsService,
  SpendingReadPort } from '../models/contracts/Services';

export class AppContainer {
  readonly database: Database = new Database();
  readonly preferences: AppPreferences = new AppPreferences();
  readonly session: SessionContext = new SessionContext(this.database);
  auth?: AuthService;
  profile?: ProfileService;
  addresses?: AddressService;
  catalog?: CatalogService;
  cart?: CartService;
  checkout?: CheckoutService;
  orders?: OrderService;
  favorites?: FavoriteService;
  budget?: BudgetService;
  statistics?: StatisticsService;
  spending?: SpendingReadPort;
}
export const appContainer: AppContainer = new AppContainer();
