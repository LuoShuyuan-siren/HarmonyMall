import { relationalStore } from '@kit.ArkData';
import { util } from '@kit.ArkTS';
import { Database } from '../../../infrastructure/database/Database';
import { SessionContext } from '../../../infrastructure/SessionContext';
import { appContainer } from '../../../infrastructure/AppContainer';
import { ErrorCode, Result } from '../../../models/contracts/Result';

export interface RefundItem {
  id: string; orderId: string; itemId: string; name: string; imageKey: string;
  quantity: number; amountCents: number; status: string; reason: string; createdAt: number;
}
export interface SupportMessage { id: string; sender: string; body: string; createdAt: number; }
export const REFUND_LIST_SQL: string = 'SELECT r.id,oi.order_id,r.item_id,oi.product_name_snapshot,oi.image_key_snapshot,oi.quantity,r.amount_cents,r.status,r.reason,r.created_at FROM refunds r JOIN order_items oi ON oi.id=r.item_id WHERE r.user_id=? ORDER BY r.created_at DESC,r.id';
export const REFUND_SOURCE_SQL: string = "SELECT COALESCE(pi.paid_cents,oi.line_total_cents) FROM order_items oi JOIN orders o ON o.id=oi.order_id LEFT JOIN payment_items pi ON pi.item_id=oi.id WHERE oi.id=? AND o.user_id=? AND o.status='PAID'";
export const REFUND_INSERT_SQL: string = "INSERT INTO refunds(id,user_id,item_id,status,reason,amount_cents,created_at,completed_at) VALUES(?,?,?,'PROCESSING',?,?,?,NULL)";
export const REFUND_COMPLETE_SQL: string = "UPDATE refunds SET status='SUCCESS',completed_at=? WHERE id=? AND user_id=? AND status='PROCESSING'";
const MESSAGE_SQL: string = 'INSERT INTO support_messages(id,user_id,sender,body,created_at) VALUES(?,?,?,?,?)';

export class AfterSalesService {
  private database: Database;
  private session: SessionContext;
  constructor(database: Database, session: SessionContext) { this.database = database; this.session = session; }
  private async run<T>(operation: (tx: relationalStore.Transaction, userId: string) => Promise<T>): Promise<Result<T>> {
    const snapshot = this.session.current();
    const userId = snapshot.userId;
    if (!userId) { return { ok: false, code: ErrorCode.UNAUTHENTICATED, message: '请先登录', retryable: false }; }
    try {
      return await this.database.run(async (store: relationalStore.RdbStore): Promise<Result<T>> => {
        if (!this.session.isCurrent(snapshot)) { return { ok: false, code: ErrorCode.SESSION_CHANGED, message: '账号已变化，请重试', retryable: true }; }
        const tx = await store.createTransaction();
        try {
          const value = await operation(tx,userId);
          await tx.commit();
          return { ok: true, value: value };
        } catch (error) { await tx.rollback(); throw new Error('After-sales operation failed'); }
      });
    } catch (error) { return { ok: false, code: ErrorCode.STORAGE_ERROR, message: '操作未完成，请检查订单后重试', retryable: true }; }
  }
  list(): Promise<Result<RefundItem[]>> {
    return this.run(async (tx: relationalStore.Transaction,userId: string): Promise<RefundItem[]> => {
      const rows = await tx.querySql(REFUND_LIST_SQL,[userId]);
      const items: RefundItem[] = [];
      try {
        while (rows.goToNextRow()) {
          items.push({ id: rows.getString(0),orderId: rows.getString(1),itemId: rows.getString(2),name: rows.getString(3),imageKey: rows.getString(4),quantity: rows.getLong(5),amountCents: rows.getLong(6),status: rows.getString(7),reason: rows.getString(8),createdAt: rows.getLong(9) });
        }
      } finally { rows.close(); }
      return items;
    });
  }
  apply(itemId: string, reason: string): Promise<Result<string>> {
    return this.run(async (tx: relationalStore.Transaction,userId: string): Promise<string> => {
      if (!reason.trim() || reason.length > 200) { throw new Error('Invalid reason'); }
      const source = await tx.querySql(REFUND_SOURCE_SQL,[itemId,userId]);
      let amount = 0;
      try { if (!source.goToFirstRow()) { throw new Error('Order unavailable'); } amount = source.getLong(0); }
      finally { source.close(); }
      const existing = await tx.querySql('SELECT id FROM refunds WHERE item_id=? AND user_id=?',[itemId,userId]);
      try { if (existing.goToFirstRow()) { return existing.getString(0); } }
      finally { existing.close(); }
      const id = util.generateRandomUUID();
      const now = Date.now();
      await tx.execute(REFUND_INSERT_SQL,[id,userId,itemId,reason.trim(),amount,now]);
      await tx.execute(MESSAGE_SQL,[util.generateRandomUUID(),userId,'SUPPORT','已收到售后申请：' + reason.trim() + '。请在售后商品卡片联系模拟客服处理。',now]);
      return id;
    });
  }
  complete(id: string): Promise<Result<boolean>> {
    return this.run(async (tx: relationalStore.Transaction,userId: string): Promise<boolean> => {
      const rows = await tx.querySql('SELECT status FROM refunds WHERE id=? AND user_id=?',[id,userId]);
      let status = '';
      try { if (rows.goToFirstRow()) { status = rows.getString(0); } }
      finally { rows.close(); }
      if (!status) { throw new Error('Refund unavailable'); }
      if (status === 'SUCCESS') { return true; }
      const now = Date.now();
      await tx.execute(REFUND_COMPLETE_SQL,[now,id,userId]);
      await tx.execute(MESSAGE_SQL,[util.generateRandomUUID(),userId,'SUPPORT','退款已模拟完成，可在“退款成功”查看。没有发生真实资金退回。',now]);
      return true;
    });
  }
  messages(): Promise<Result<SupportMessage[]>> {
    return this.run(async (tx: relationalStore.Transaction,userId: string): Promise<SupportMessage[]> => {
      const rows = await tx.querySql('SELECT id,sender,body,created_at FROM (SELECT id,sender,body,created_at FROM support_messages WHERE user_id=? ORDER BY created_at DESC,rowid DESC LIMIT 200) ORDER BY created_at,id',[userId]);
      const items: SupportMessage[] = [];
      try { while (rows.goToNextRow()) { items.push({ id: rows.getString(0),sender: rows.getString(1),body: rows.getString(2),createdAt: rows.getLong(3) }); } }
      finally { rows.close(); }
      return items;
    });
  }
  send(body: string): Promise<Result<boolean>> {
    return this.run(async (tx: relationalStore.Transaction,userId: string): Promise<boolean> => {
      if (!body.trim() || body.length > 500) { throw new Error('Invalid message'); }
      const now = Date.now();
      await tx.execute(MESSAGE_SQL,[util.generateRandomUUID(),userId,'USER',body.trim(),now]);
      const reply = body.includes('退款') || body.includes('售后') ? '已记录您的售后问题。请从订单详情申请退款，再从处理中商品卡片进入此对话，确认模拟退款。' : '您好，这里是简物本地模拟客服。您可以咨询订单、优惠券或退款问题；退款进度请查看退款/售后页面。';
      await tx.execute(MESSAGE_SQL,[util.generateRandomUUID(),userId,'SUPPORT',reply,now+1]);
      return true;
    });
  }
}
export const afterSales: AfterSalesService = new AfterSalesService(appContainer.database,appContainer.session);
