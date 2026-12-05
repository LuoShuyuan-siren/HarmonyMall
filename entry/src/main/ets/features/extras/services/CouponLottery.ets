import { relationalStore } from '@kit.ArkData';
import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { util } from '@kit.ArkTS';
import { appContainer } from '../../../infrastructure/AppContainer';
import { ErrorCode, Result } from '../../../models/contracts/Result';

export interface Coupon { id: string; amountCents: number; orderId: string; createdAt: number; }
export const PRIZE_CENTS: number[] = [50, 100, 200, 500, 1000, 2000, 5000, 9900];
export const PRIZE_WEIGHTS: number[] = [4000, 2500, 1500, 1000, 500, 300, 150, 50];
export function prizeForTicket(ticket: number): number {
  if (!Number.isInteger(ticket) || ticket < 0 || ticket >= 10000) { throw new Error('Invalid ticket'); }
  let upper = 0;
  for (let i = 0; i < PRIZE_WEIGHTS.length; i++) {
    upper += PRIZE_WEIGHTS[i];
    if (ticket < upper) { return PRIZE_CENTS[i]; }
  }
  throw new Error('Invalid prize configuration');
}
export function drawTicket(): number {
  const random = cryptoFramework.createRandom();
  while (true) {
    const bytes = random.generateRandomSync(4).data;
    const value = bytes[0] * 16777216 + bytes[1] * 65536 + bytes[2] * 256 + bytes[3];
    if (value < 4294960000) { return value % 10000; }
  }
}
export async function getOrderCoupon(orderId: string, draw: boolean = false): Promise<Result<Coupon | undefined>> {
  const snapshot = appContainer.session.current();
  const userId = snapshot.userId;
  if (!userId) { return { ok: false, code: ErrorCode.UNAUTHENTICATED, message: '请先登录', retryable: false }; }
  try {
    return await appContainer.database.run(async (database: relationalStore.RdbStore): Promise<Result<Coupon | undefined>> => {
      if (!appContainer.session.isCurrent(snapshot)) {
        return { ok: false, code: ErrorCode.SESSION_CHANGED, message: '账号已变化，请重试', retryable: true };
      }
      const tx = await database.createTransaction();
      try {
        const order = await tx.querySql('SELECT COALESCE((SELECT paid_cents FROM payments WHERE order_id=orders.id),total_cents)-COALESCE((SELECT SUM(r.amount_cents) FROM refunds r JOIN order_items oi ON oi.id=r.item_id WHERE oi.order_id=orders.id AND r.status=\'SUCCESS\'),0),status FROM orders WHERE id=? AND user_id=?', [orderId,userId]);
        let eligible = false;
        try { eligible = order.goToFirstRow() && order.getLong(0) >= 50000 && order.getString(1) === 'PAID'; }
        finally { order.close(); }
        if (!eligible) {
          await tx.rollback();
          return { ok: false, code: ErrorCode.VALIDATION_ERROR, message: '仅单笔已支付满500元的订单可抽奖', retryable: false };
        }
        const rows = await tx.querySql('SELECT id,amount_cents,created_at FROM coupons WHERE order_id=? AND user_id=?', [orderId,userId]);
        let coupon: Coupon | undefined = undefined;
        try {
          if (rows.goToFirstRow()) { coupon = { id: rows.getString(0), amountCents: rows.getLong(1), createdAt: rows.getLong(2), orderId: orderId }; }
        } finally { rows.close(); }
        if (!coupon && draw) {
          coupon = { id: util.generateRandomUUID(), amountCents: prizeForTicket(drawTicket()), orderId: orderId, createdAt: Date.now() };
          await tx.execute('INSERT INTO coupons(id,user_id,order_id,amount_cents,created_at) VALUES(?,?,?,?,?)',
            [coupon.id,userId,orderId,coupon.amountCents,coupon.createdAt]);
        }
        await tx.commit();
        return { ok: true, value: coupon };
      } catch (error) { await tx.rollback(); throw new Error('Lottery failed'); }
    });
  } catch (error) { return { ok: false, code: ErrorCode.STORAGE_ERROR, message: '抽奖暂时不可用，请重试', retryable: true }; }
}
