import { SpendingLedgerRepository } from '../../../main/ets/features/extras/repositories/SpendingLedgerRepository';
import { StatisticsViewModel } from '../../../main/ets/features/extras/viewmodels/StatisticsViewModel';
import { describe, it, expect } from '@ohos/hypium';
import { abilityDelegatorRegistry } from '@kit.TestKit';
import { UIAbility } from '@kit.AbilityKit';
import { relationalStore } from '@kit.ArkData';
import { Database } from '../../../main/ets/infrastructure/database/Database';
import { CREATE_SCHEMA } from '../../../main/ets/infrastructure/database/Schema';
import { SessionContext } from '../../../main/ets/infrastructure/SessionContext';
import { AfterSalesService } from '../../../main/ets/features/shopping/services/AfterSalesService';
import { ShoppingRepository } from '../../../main/ets/features/shopping/repositories/ShoppingRepository';

export default function afterSalesRegression(): void {
  describe('AfterSalesRegression', () => {
    it('migrates v4 and isolates refunds and persistent support messages', 0, async () => {
      const ability = await abilityDelegatorRegistry.getAbilityDelegator().getCurrentTopAbility() as UIAbility;
      const name = 'AfterSalesRegression_' + Date.now() + '.db';
      const old = await relationalStore.getRdbStore(ability.context,{ name: name, securityLevel: relationalStore.SecurityLevel.S3,encrypt: true });
      await old.execute('PRAGMA foreign_keys = ON');
      for (const sql of CREATE_SCHEMA.slice(0,-4)) { await old.executeSql(sql); }
      await old.executeSql("INSERT INTO users VALUES('u','refund_test','Test',0,0)");
      await old.executeSql("INSERT INTO users VALUES('v','refund_other','Other',0,0)");
      await old.executeSql("INSERT INTO orders VALUES('o','u','PAID',200,'T','T','T','T','r',0,1,NULL)");
      await old.executeSql("INSERT INTO orders VALUES('p','u','PENDING_PAYMENT',200,'T','T','T','T','p',0,NULL,NULL)");
      await old.executeSql("INSERT INTO order_items VALUES('i','o','product','Snapshot','cat','Category','ceramic_cup',100,2,200)");
      await old.executeSql("INSERT INTO order_items VALUES('ip','p','product','Pending','cat','Category','ceramic_cup',100,2,200)");
      await old.executeSql("INSERT INTO coupons VALUES('coupon','u',NULL,50,0)");
      await old.executeSql("INSERT INTO payments VALUES('o','u','coupon','ALIPAY',50,150,1)");
      await old.executeSql("INSERT INTO payment_items VALUES('i',150)");
      old.version = 4;
      await old.close();
      const database = new Database(name);
      await database.initialize(ability.context);
      const session = new SessionContext(database);
      const service = new AfterSalesService(database,session);
      expect((await service.list()).ok).assertFalse();
      await session.replace('u');
      expect((await service.apply('ip','test')).ok).assertFalse();
      const applications = await Promise.all([service.apply('i','quality'),service.apply('i','duplicate')]);
      if (applications[0].ok === false || applications[1].ok === false) { throw new Error('Apply failed'); }
      expect(applications[0].value).assertEqual(applications[1].value);
      const first = await service.list();
      if (first.ok === false) { throw new Error(first.message); }
      expect(first.value.length).assertEqual(1);
      expect(first.value[0].amountCents).assertEqual(150);
      expect(first.value[0].status).assertEqual('PROCESSING');
      const id = first.value[0].id;
      const repository = new ShoppingRepository(database,session);
      const before = await repository.getMonthlySpend('1970-01');
      if (before.ok === false) { throw new Error(before.message); }
      expect(before.value.totalCents).assertEqual(150);
      const ledger = new SpendingLedgerRepository(database,session);
      const entries = await ledger.list(session.current(),'1970-01');
      expect(entries.length).assertEqual(1);
      expect(entries[0].netCents).assertEqual(150);
      expect(entries[0].quantity).assertEqual(2);
      expect(entries[0].name).assertEqual('Snapshot');
      expect(entries[0].refunded).assertFalse();
      expect((await ledger.list(session.current(),'1970-02')).length).assertEqual(0);
      const model = new StatisticsViewModel(session);
      model.month = '2024-02';
      model.stats = { month: '2024-02',totalCents: 2900,paidOrderCount: 1,categories: [] };
      expect(model.dailyAverage()).assertEqual(100);
      expect((await service.send('refund please')).ok).assertTrue();
      expect((await service.send('  ')).ok).assertFalse();
      const messages = await service.messages();
      if (messages.ok === false) { throw new Error(messages.message); }
      expect(messages.value.length).assertEqual(3);
      await session.replace('v');
      const other = await service.list();
      if (other.ok === false) { throw new Error(other.message); }
      expect(other.value.length).assertEqual(0);
      expect((await ledger.list(session.current(),'1970-01')).length).assertEqual(0);
      expect((await service.apply('i','forbidden')).ok).assertFalse();
      expect((await service.complete(id)).ok).assertFalse();
      const otherMessages = await service.messages();
      if (otherMessages.ok === false) { throw new Error(otherMessages.message); }
      expect(otherMessages.value.length).assertEqual(0);
      await session.replace('u');
      expect((await service.complete(id)).ok).assertTrue();
      expect((await service.complete(id)).ok).assertTrue();
      const restored = new AfterSalesService(database,session);
      const completed = await restored.list();
      if (completed.ok === false) { throw new Error(completed.message); }
      expect(completed.value[0].status).assertEqual('SUCCESS');
      const after = await repository.getMonthlySpend('1970-01');
      if (after.ok === false) { throw new Error(after.message); }
      expect(after.value.totalCents).assertEqual(0);
      const refundedEntries = await ledger.list(session.current(),'1970-01');
      expect(refundedEntries.length).assertEqual(1);
      expect(refundedEntries[0].netCents).assertEqual(0);
      expect(refundedEntries[0].refunded).assertTrue();
      const finalMessages = await restored.messages();
      if (finalMessages.ok === false) { throw new Error(finalMessages.message); }
      expect(finalMessages.value.length).assertEqual(4);
    });
  });
}
