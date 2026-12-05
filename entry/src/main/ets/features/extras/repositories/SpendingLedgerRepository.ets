import { relationalStore } from '@kit.ArkData';
import { Database } from '../../../infrastructure/database/Database';
import { SessionContext } from '../../../infrastructure/SessionContext';
import { SessionSnapshot } from '../../../models/Models';
import { shanghaiMonthRange } from '../../../common/utils/DomainRules';

export interface LedgerEntry {
  id: string; orderId: string; name: string; imageKey: string; category: string;
  quantity: number; netCents: number; paidAt: number; refunded: boolean;
}
export const LEDGER_SQL: string = "SELECT oi.id,o.id,oi.product_name_snapshot,oi.image_key_snapshot,oi.category_name_snapshot,oi.quantity,COALESCE(pi.paid_cents,oi.line_total_cents)-CASE WHEN r.status='SUCCESS' THEN r.amount_cents ELSE 0 END,o.paid_at,CASE WHEN r.status='SUCCESS' THEN 1 ELSE 0 END FROM orders o JOIN order_items oi ON oi.order_id=o.id LEFT JOIN payment_items pi ON pi.item_id=oi.id LEFT JOIN refunds r ON r.item_id=oi.id WHERE o.user_id=? AND o.status='PAID' AND o.paid_at>=? AND o.paid_at<? ORDER BY o.paid_at DESC,oi.id";

export class SpendingLedgerRepository {
  private database: Database;
  private session: SessionContext;
  constructor(database: Database, session: SessionContext) { this.database = database; this.session = session; }
  async list(snapshot: SessionSnapshot, month: string): Promise<LedgerEntry[]> {
    const range = shanghaiMonthRange(month);
    return this.database.run(async (store: relationalStore.RdbStore): Promise<LedgerEntry[]> => {
      const userId = snapshot.userId;
      if (!userId || !this.session.isCurrent(snapshot)) { throw new Error('Session changed'); }
      const rows = await store.querySql(LEDGER_SQL,[userId,range.start,range.end]);
      const entries: LedgerEntry[] = [];
      try {
        while (rows.goToNextRow()) {
          const cents = rows.getLong(6);
          if (!Number.isSafeInteger(cents) || cents < 0) { throw new Error('Invalid ledger amount'); }
          entries.push({ id: rows.getString(0),orderId: rows.getString(1),name: rows.getString(2),imageKey: rows.getString(3),category: rows.getString(4),quantity: rows.getLong(5),netCents: cents,paidAt: rows.getLong(7),refunded: rows.getLong(8) === 1 });
        }
      } finally { rows.close(); }
      return entries;
    });
  }
}
