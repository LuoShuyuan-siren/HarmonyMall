import { SpendingReadPortImpl } from '../../../main/ets/features/shopping/services/ShoppingServices';
import { describe, it, expect } from '@ohos/hypium';
import { abilityDelegatorRegistry } from '@kit.TestKit';
import { UIAbility } from '@kit.AbilityKit';
import { Database } from '../../../main/ets/infrastructure/database/Database';
import { SessionContext } from '../../../main/ets/infrastructure/SessionContext';
import { BudgetRepository } from '../../../main/ets/features/extras/repositories/BudgetRepository';
import { BudgetServiceImpl } from '../../../main/ets/features/extras/services/BudgetServiceImpl';
import { ShoppingRepository } from '../../../main/ets/features/shopping/repositories/ShoppingRepository';
import { BudgetViewModel } from '../../../main/ets/features/extras/viewmodels/BudgetViewModel';

export default function budgetRegression(): void {
  describe('BudgetRegression', () => {
    it('saves reads updates and isolates monthly budgets', 0, async () => {
      const ability = await abilityDelegatorRegistry.getAbilityDelegator().getCurrentTopAbility() as UIAbility;
      const database = new Database('BudgetRegression_' + Date.now() + '.db');
      await database.initialize(ability.context);
      await database.run(async (store) => {
        await store.executeSql("INSERT INTO users VALUES('u','budget_regression','Test',0,0)");
        await store.executeSql("INSERT INTO users VALUES('v','budget_other','Other',0,0)");
      });
      const session = new SessionContext(database);
      const repository = new BudgetRepository(database,session);
      const spending = new SpendingReadPortImpl(new ShoppingRepository(database,session));
      const service = new BudgetServiceImpl(repository,session,spending);
      expect((await service.getBudget('2026-12')).ok).assertFalse();
      await session.replace('u');
      const initial = await service.getBudget('2026-12');
      if (initial.ok === false) { throw new Error(initial.message); }
      expect(initial.value === undefined).assertTrue();
      const created = await service.setBudget('2026-12',3000000);
      if (created.ok === false) { throw new Error('Create budget: ' + created.message); }
      expect(created.value.limitCents).assertEqual(3000000);
      const reopened = new BudgetServiceImpl(new BudgetRepository(database,session),session,spending);
      const read = await reopened.getBudget('2026-12');
      if (read.ok === false) { throw new Error(read.message); }
      expect(read.value?.limitCents).assertEqual(3000000);
      const updated = await service.setBudget('2026-12',10000);
      if (updated.ok === false) { throw new Error(updated.message); }
      expect(updated.value.limitCents).assertEqual(10000);
      expect((await service.setBudget('2026-11',0)).ok).assertTrue();
      const november = await service.getBudget('2026-11');
      if (november.ok === false) { throw new Error(november.message); }
      expect(november.value?.limitCents).assertEqual(0);
      const impact = await service.getImpact('2026-12',20000);
      if (impact.ok === false) { throw new Error(impact.message); }
      expect(impact.value.limitCents).assertEqual(10000);
      expect(impact.value.projectedRemainingCents).assertEqual(-10000);
      expect(impact.value.exceedsBudget).assertTrue();
      await session.replace('v');
      const other = await service.getBudget('2026-12');
      if (other.ok === false) { throw new Error(other.message); }
      expect(other.value === undefined).assertTrue();
      expect((await service.setBudget('2026-12',5000)).ok).assertTrue();
      await session.replace('u');
      const model = new BudgetViewModel(session,service);
      model.month = '2026-12';
      await model.load();
      expect(model.budget?.limitCents).assertEqual(10000);
      model.editBudgetInput('30000.00');
      await model.save();
      expect(model.error).assertEqual('');
      expect(model.notice).assertEqual('预算已保存');
      expect(model.budget?.limitCents).assertEqual(3000000);
      await model.shiftMonth(-1);
      expect(model.budget?.limitCents).assertEqual(0);
      await model.shiftMonth(1);
      expect(model.budget?.limitCents).assertEqual(3000000);
      const freshModel = new BudgetViewModel(session,reopened);
      freshModel.month = '2026-12';
      await freshModel.load();
      expect(freshModel.budget?.limitCents).assertEqual(3000000);
    });
  });
}
