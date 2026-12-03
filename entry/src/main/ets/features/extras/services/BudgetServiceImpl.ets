import { BudgetService, SpendingReadPort } from '../../../models/contracts/Services';
import { Budget, BudgetImpact, SessionSnapshot } from '../../../models/Models';
import { ErrorCode, Result } from '../../../models/contracts/Result';
import { requireCents, shanghaiMonthRange } from '../../../common/utils/DomainRules';
import { SessionContext } from '../../../infrastructure/SessionContext';
import { BudgetRepository } from '../repositories/BudgetRepository';
import { budgetImpact, fail, validStats } from './ExtrasRules';

export class BudgetServiceImpl implements BudgetService {
  private repository: BudgetRepository;
  private session: SessionContext;
  private spending?: SpendingReadPort;
  constructor(repository: BudgetRepository, session: SessionContext, spending?: SpendingReadPort) {
    this.repository = repository; this.session = session; this.spending = spending;
  }
  async getBudget(month: string): Promise<Result<Budget | undefined>> {
    const snapshot: SessionSnapshot = this.session.current();
    if (!snapshot.userId) { return fail(ErrorCode.UNAUTHENTICATED, '请先登录'); }
    try { shanghaiMonthRange(month); } catch (error) { return fail(ErrorCode.VALIDATION_ERROR, '月份格式应为 YYYY-MM'); }
    try {
      const value = await this.repository.find(snapshot, month);
      if (!this.session.isCurrent(snapshot)) { return fail(ErrorCode.SESSION_CHANGED, '登录状态已变化'); }
      return { ok: true, value: value };
    } catch (error) { return this.storageFailure(snapshot); }
  }
  async setBudget(month: string, limitCents: number): Promise<Result<Budget>> {
    const snapshot: SessionSnapshot = this.session.current();
    if (!snapshot.userId) { return fail(ErrorCode.UNAUTHENTICATED, '请先登录'); }
    try { shanghaiMonthRange(month); requireCents(limitCents); }
    catch (error) { return fail(ErrorCode.VALIDATION_ERROR, '月份或预算金额无效'); }
    try {
      const value: Budget = await this.repository.save(snapshot, month, limitCents);
      if (!this.session.isCurrent(snapshot)) { return fail(ErrorCode.SESSION_CHANGED, '登录状态已变化'); }
      return { ok: true, value: value };
    } catch (error) { return this.storageFailure(snapshot); }
  }
  async getImpact(month: string, projectedCents: number): Promise<Result<BudgetImpact>> {
    const snapshot: SessionSnapshot = this.session.current();
    if (!snapshot.userId) { return fail(ErrorCode.UNAUTHENTICATED, '请先登录'); }
    try { shanghaiMonthRange(month); requireCents(projectedCents); }
    catch (error) { return fail(ErrorCode.VALIDATION_ERROR, '月份或预计金额无效'); }
    const spending: SpendingReadPort | undefined = this.spending;
    if (spending === undefined) { return fail(ErrorCode.STORAGE_ERROR, '消费数据服务尚未接入', false); }
    try {
      const budget = await this.repository.find(snapshot, month);
      if (!this.session.isCurrent(snapshot)) { return fail(ErrorCode.SESSION_CHANGED, '登录状态已变化'); }
      const stats = await spending.getMonthlySpend(month);
      if (!this.session.isCurrent(snapshot)) { return fail(ErrorCode.SESSION_CHANGED, '登录状态已变化'); }
      if (stats.ok === false) { return stats; }
      if (!validStats(stats.value, month)) { return fail(ErrorCode.STORAGE_ERROR, '消费数据校验失败'); }
      try {
        return { ok: true, value: budgetImpact(month, budget, stats.value.totalCents, projectedCents) };
      } catch (error) { return fail(ErrorCode.VALIDATION_ERROR, '预算计算超出安全金额范围'); }
    } catch (error) { return this.storageFailure(snapshot); }
  }
  private storageFailure<T>(snapshot: SessionSnapshot): Result<T> {
    if (!this.session.isCurrent(snapshot)) { return fail(ErrorCode.SESSION_CHANGED, '登录状态已变化'); }
    return fail(ErrorCode.STORAGE_ERROR, '预算数据访问失败，请重试', true);
  }
}
