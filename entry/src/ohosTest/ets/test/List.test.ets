import budgetRegression from './BudgetRegression.test';
import afterSalesRegression from './AfterSalesRegression.test';
import shoppingRegression from './ShoppingRegression.test';
import abilityTest from './Ability.test';
import favoriteIntegrationTest from './FavoriteIntegration.test';

export default function testsuite() {
  budgetRegression();
  afterSalesRegression();
  shoppingRegression();
  abilityTest();
  favoriteIntegrationTest();
}
