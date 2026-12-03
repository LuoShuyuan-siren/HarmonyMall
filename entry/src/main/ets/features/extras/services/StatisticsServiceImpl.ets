import { StatisticsService, SpendingReadPort } from '../../../models/contracts/Services';
import { MonthlyStats, SessionSnapshot, CategorySpend } from '../../../models/Models';
import { ErrorCode, Result } from '../../../models/contracts/Result';
import { shanghaiMonthRange } from '../../../common/utils/DomainRules';
import { SessionContext } from '../../../infrastructure/SessionContext';
import { fail, validStats } from './ExtrasRules';

export class StatisticsServiceImpl implements StatisticsService {
  private session: SessionContext;
  private spending?: SpendingReadPort;
  constructor(session: SessionContext, spending?: SpendingReadPort) { this.session = session; this.spending = spending; }
  async getMonthlyStats(month: string): Promise<Result<MonthlyStats>> {
    const snapshot: SessionSnapshot = this.session.current();
    if (!snapshot.userId) { return fail(ErrorCode.UNAUTHENTICATED, '请先登录'); }
    try { shanghaiMonthRange(month); } catch (error) { return fail(ErrorCode.VALIDATION_ERROR, '月份格式应为 YYYY-MM'); }
    const spending: SpendingReadPort | undefined = this.spending;
    if (spending === undefined) { return fail(ErrorCode.STORAGE_ERROR, '消费数据服务尚未接入'); }
    try {
      const result = await spending.getMonthlySpend(month);
      if (!this.session.isCurrent(snapshot)) { return fail(ErrorCode.SESSION_CHANGED, '登录状态已变化'); }
      if (result.ok === false) { return result; }
      if (!validStats(result.value, month)) { return fail(ErrorCode.STORAGE_ERROR, '消费数据校验失败'); }
      const categories: CategorySpend[] = result.value.categories.slice();
      categories.sort((a: CategorySpend, b: CategorySpend): number => {
        if (a.amountCents !== b.amountCents) { return b.amountCents - a.amountCents; }
        return a.categoryId < b.categoryId ? -1 : a.categoryId > b.categoryId ? 1 : 0;
      });
      return { ok: true, value: { month: month, totalCents: result.value.totalCents,
        paidOrderCount: result.value.paidOrderCount, categories: categories } };
    } catch (error) {
      if (!this.session.isCurrent(snapshot)) { return fail(ErrorCode.SESSION_CHANGED, '登录状态已变化'); }
      return fail(ErrorCode.STORAGE_ERROR, '消费数据读取失败，请重试', true);
    }
  }
}
