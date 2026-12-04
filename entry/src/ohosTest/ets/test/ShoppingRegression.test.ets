import { describe, it, expect } from '@ohos/hypium';
import { abilityDelegatorRegistry } from '@kit.TestKit';
import { UIAbility } from '@kit.AbilityKit';
import { Database } from '../../../main/ets/infrastructure/database/Database';
import { SessionContext } from '../../../main/ets/infrastructure/SessionContext';
import { ShoppingRepository } from '../../../main/ets/features/shopping/repositories/ShoppingRepository';
import { CheckoutServiceImpl, QuoteStore, OrderServiceImpl, setNextSimulatedPaymentFailure } from '../../../main/ets/features/shopping/services/ShoppingServices';
import { CartCheckoutSource } from '../../../main/ets/models/Models';

export default function shoppingRegression(): void {
  describe('ShoppingRegression', () => {
    it('create order reads uncommitted rows and retry is idempotent', 0, async () => {
      const ability = await abilityDelegatorRegistry.getAbilityDelegator().getCurrentTopAbility() as UIAbility;
      const database = new Database('ShoppingRegression_' + Date.now() + '.db');
      await database.initialize(ability.context);
      await database.transaction(async (store) => {
        await store.executeSql("INSERT INTO users VALUES ('u','regression','Test',0,0)");
        await store.executeSql("INSERT INTO categories VALUES ('c','Test',0)");
        await store.executeSql("INSERT INTO products VALUES ('p','c','Test','',100,'test',1,0,0)");
        await store.executeSql("INSERT INTO addresses VALUES ('a','u','Test','12345678','Test','Test',1,0,0)");
      });
      const session = new SessionContext(database);
      await session.replace('u');
      const repository = new ShoppingRepository(database, session);
      const added = await repository.add('p', 2);
      if (added.ok === false) { throw new Error(added.message); }
      const source: CartCheckoutSource = { kind: 'CART', cartItemIds: [added.value.items[0].item.id] };
      const checkout = new CheckoutServiceImpl(repository, new QuoteStore());
      const quote = await checkout.quote(source, 'a');
      if (quote.ok === false) { throw new Error(quote.message); }
      const created = await checkout.createOrder(quote.value.quoteId, 'regression-request-0001');
      if (created.ok === false) { throw new Error(created.message); }
      expect(created.value.order.totalCents).assertEqual(200);
      expect(created.value.items.length).assertEqual(1);
      const again = await checkout.createOrder(quote.value.quoteId, 'regression-request-0001');
      if (again.ok === false) { throw new Error(again.message); }
      expect(again.value.order.id).assertEqual(created.value.order.id);
      const cart = await repository.getCart();
      if (cart.ok === false) { throw new Error(cart.message); }
      expect(cart.value.items.length).assertEqual(0);
      await database.run(async (store) => {
        await store.executeSql('INSERT INTO coupons VALUES(?,?,?,?,?)', ['coupon','u',created.value.order.id,50,Date.now()]);
      });
      const orders = new OrderServiceImpl(repository,session);
      setNextSimulatedPaymentFailure(true);
      const failed = await orders.simulatePay(created.value.order.id,{ method: 'ALIPAY', couponId: 'coupon' });
      expect(failed.ok).assertFalse();
      const paid = await orders.simulatePay(created.value.order.id,{ method: 'ALIPAY', couponId: 'coupon' });
      if (paid.ok === false) { throw new Error(paid.message); }
      const repeated = await orders.simulatePay(created.value.order.id,{ method: 'DOUYIN', couponId: 'coupon' });
      expect(repeated.ok).assertTrue();
      await database.run(async (store) => {
        const receipt = await store.querySql('SELECT method,discount_cents,paid_cents FROM payments WHERE order_id=?', [created.value.order.id]);
        try {
          expect(receipt.goToFirstRow()).assertTrue();
          expect(receipt.getString(0)).assertEqual('ALIPAY');
          expect(receipt.getLong(1)).assertEqual(50);
          expect(receipt.getLong(2)).assertEqual(150);
          expect(receipt.goToNextRow()).assertFalse();
        } finally { receipt.close(); }
      });
      const addedAgain = await repository.add('p',1);
      if (addedAgain.ok === false) { throw new Error(addedAgain.message); }
      const nextSource: CartCheckoutSource = { kind: 'CART', cartItemIds: [addedAgain.value.items[0].item.id] };
      const nextQuote = await checkout.quote(nextSource,'a');
      if (nextQuote.ok === false) { throw new Error(nextQuote.message); }
      const nextOrder = await checkout.createOrder(nextQuote.value.quoteId,'regression-request-0002');
      if (nextOrder.ok === false) { throw new Error(nextOrder.message); }
      const reused = await orders.simulatePay(nextOrder.value.order.id,{ method: 'WECHAT',couponId:'coupon' });
      expect(reused.ok).assertFalse();
      const withoutCoupon = await orders.simulatePay(nextOrder.value.order.id,{ method: 'DOUYIN' });
      expect(withoutCoupon.ok).assertTrue();
      const month = new Date(Date.now()+8*3600000).toISOString().substring(0,7);
      const stats = await repository.getMonthlySpend(month);
      if (stats.ok === false) { throw new Error(stats.message); }
      expect(stats.value.totalCents).assertEqual(250);
      expect(stats.value.categories[0].amountCents).assertEqual(250);

    });
  });
}
