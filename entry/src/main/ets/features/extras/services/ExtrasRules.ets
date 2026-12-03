import { MonthlyStats, Budget, BudgetImpact } from '../../../models/Models';
import { requireCents } from '../../../common/utils/DomainRules';
import { ErrorCode, Result } from '../../../models/contracts/Result';

export function fail<T>(code: ErrorCode, message: string, retryable: boolean = false): Result<T> {
  return { ok: false, code: code, message: message, retryable: retryable };
}

export function validStats(stats: MonthlyStats, month: string): boolean {
  if (stats.month !== month || !Number.isSafeInteger(stats.totalCents) || stats.totalCents < 0 ||
    !Number.isSafeInteger(stats.paidOrderCount) || stats.paidOrderCount < 0) { return false; }
  let total: number = 0;
  const ids: string[] = [];
  for (const category of stats.categories) {
    if (category.categoryId.trim().length === 0 || category.categoryName.trim().length === 0 ||
      ids.includes(category.categoryId) || !Number.isSafeInteger(category.amountCents) || category.amountCents < 0) { return false; }
    ids.push(category.categoryId);
    total += category.amountCents;
    if (!Number.isSafeInteger(total)) { return false; }
  }
  return total === stats.totalCents && (stats.paidOrderCount > 0 ||
    (stats.totalCents === 0 && stats.categories.length === 0));
}

export function budgetImpact(month: string, budget: Budget | undefined, spent: number, projected: number): BudgetImpact {
  requireCents(spent);
  requireCents(projected);
  if (budget === undefined) {
    return { month: month, spentCents: spent, projectedCents: projected, exceedsBudget: false };
  }
  requireCents(budget.limitCents);
  const remaining: number = budget.limitCents - spent;
  const after: number = remaining - projected;
  if (!Number.isSafeInteger(remaining) || !Number.isSafeInteger(after)) { throw new Error('Unsafe budget result'); }
  return { month: month, limitCents: budget.limitCents, spentCents: spent, remainingCents: remaining,
    projectedCents: projected, projectedRemainingCents: after, exceedsBudget: after < 0 };
}
