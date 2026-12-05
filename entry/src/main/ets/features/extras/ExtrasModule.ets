import { SpendingLedgerRepository } from './repositories/SpendingLedgerRepository';
import { Database } from '../../infrastructure/database/Database';
import { SessionContext } from '../../infrastructure/SessionContext';
import { SpendingReadPort } from '../../models/contracts/Services';
import { FavoriteRepository } from './repositories/FavoriteRepository';
import { BudgetRepository } from './repositories/BudgetRepository';
import { FavoriteServiceImpl } from './services/FavoriteServiceImpl';
import { BudgetServiceImpl } from './services/BudgetServiceImpl';
import { StatisticsServiceImpl } from './services/StatisticsServiceImpl';
import { FavoritesViewModel } from './viewmodels/FavoritesViewModel';
import { BudgetViewModel } from './viewmodels/BudgetViewModel';
import { StatisticsViewModel } from './viewmodels/StatisticsViewModel';

// Owned by Extras; the application owner injects the existing shared instances.
// Recreate this module when a previously absent SpendingReadPort becomes available.
export class ExtrasModule {
  readonly favorites: FavoriteServiceImpl;
  readonly budget: BudgetServiceImpl;
  readonly statistics: StatisticsServiceImpl;
  readonly favoritesViewModel: FavoritesViewModel;
  readonly budgetViewModel: BudgetViewModel;
  readonly statisticsViewModel: StatisticsViewModel;
  constructor(database: Database, session: SessionContext, spending?: SpendingReadPort) {
    this.favorites = new FavoriteServiceImpl(new FavoriteRepository(database, session), session);
    this.budget = new BudgetServiceImpl(new BudgetRepository(database, session), session, spending);
    this.statistics = new StatisticsServiceImpl(session, spending);
    this.favoritesViewModel = new FavoritesViewModel(this.favorites, session);
    this.budgetViewModel = new BudgetViewModel(session, this.budget);
    this.statisticsViewModel = new StatisticsViewModel(session, this.statistics, new SpendingLedgerRepository(database,session));
  }
  // Account/session integration must call this immediately after logout or account replacement,
  // including when a page remains visible; SessionContext itself has no subscription API.
  synchronizeSession(): void {
    this.favoritesViewModel.synchronizeSession();
    this.budgetViewModel.synchronizeSession();
    this.statisticsViewModel.synchronizeSession();
  }
}
