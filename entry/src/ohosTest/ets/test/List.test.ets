import shoppingRegression from './ShoppingRegression.test';
import abilityTest from './Ability.test';
import favoriteIntegrationTest from './FavoriteIntegration.test';

export default function testsuite() {
  shoppingRegression();
  abilityTest();
  favoriteIntegrationTest();
}
