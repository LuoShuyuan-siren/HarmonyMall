import { relationalStore } from '@kit.ArkData';
import { util } from '@kit.ArkTS';
import { appContainer } from '../../../infrastructure/AppContainer';
import { ErrorCode, Result } from '../../../models/contracts/Result';
import { drawTicket, prizeForTicket } from './CouponLottery';

export interface CheckinStatus {
  total: number;
  signedToday: boolean;
  rewardCents: number;
}

// Local course-demo calendar. No server clock is available.
export function checkinDay(now: Date): string {
  return now.getFullYear().toString() + '-' + (now.getMonth() + 1).toString().padStart(2, '0') + '-' + now.getDate().toString().padStart(2, '0');
}

export async function checkin(sign: boolean = false): Promise<Result<CheckinStatus>> {
  const snapshot = appContainer.session.current();
  const userId = snapshot.userId;
  if (!userId) { return { ok: false, code: ErrorCode.UNAUTHENTICATED, message: '请先登录', retryable: false }; }
  try {
    return await appContainer.database.run(async (store: relationalStore.RdbStore): Promise<Result<CheckinStatus>> => {
      if (!appContainer.session.isCurrent(snapshot)) {
        return { ok: false, code: ErrorCode.SESSION_CHANGED, message: '账号已变化，请重试', retryable: true };
      }
      const tx = await store.createTransaction();
      try {
        const now = Date.now();
        const day = checkinDay(new Date(now));
        if (sign) {
          await tx.execute('INSERT OR IGNORE INTO checkins(user_id,day,created_at) VALUES(?,?,?)', [userId, day, now]);
        }
        const rows = await tx.querySql('SELECT COUNT(*),COALESCE(MAX(CASE WHEN day=? THEN 1 ELSE 0 END),0) FROM checkins WHERE user_id=?', [day,userId]);
        let total = 0;
        let signedToday = false;
        try { if (rows.goToFirstRow()) { total = rows.getLong(0); signedToday = rows.getLong(1) === 1; } }
        finally { rows.close(); }
        let rewardCents = 0;
        if (sign && total > 0 && total % 30 === 0) {
          const cycle = total / 30;
          const existing = await tx.querySql('SELECT coupons.amount_cents FROM checkin_rewards JOIN coupons ON coupons.id=checkin_rewards.coupon_id WHERE checkin_rewards.user_id=? AND cycle=?', [userId,cycle]);
          try { if (existing.goToFirstRow()) { rewardCents = existing.getLong(0); } }
          finally { existing.close(); }
          if (rewardCents === 0) {
            const couponId = util.generateRandomUUID();
            rewardCents = prizeForTicket(drawTicket());
            await tx.execute('INSERT INTO coupons(id,user_id,order_id,amount_cents,created_at) VALUES(?,?,NULL,?,?)', [couponId,userId,rewardCents,now]);
            await tx.execute('INSERT INTO checkin_rewards(user_id,cycle,coupon_id) VALUES(?,?,?)', [userId,cycle,couponId]);
          }
        }
        await tx.commit();
        return { ok: true, value: { total: total, signedToday: signedToday, rewardCents: rewardCents } };
      } catch (error) { await tx.rollback(); throw new Error('Checkin failed'); }
    });
  } catch (error) {
    return { ok: false, code: ErrorCode.STORAGE_ERROR, message: '签到暂时不可用，请重试', retryable: true };
  }
}
