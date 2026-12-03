import { appContainer } from '../../../infrastructure/AppContainer';
import { Order, PageResult, SessionSnapshot, UserProfile } from '../../../models/Models';
import { ErrorCode, Result } from '../../../models/contracts/Result';

export const ACCOUNT_REVISION = 'harmonyMallAccountRevision';

export function refreshAccount(): void {
  const revision = AppStorage.get<number>(ACCOUNT_REVISION) ?? 0;
  AppStorage.setOrCreate<number>(ACCOUNT_REVISION, revision + 1);
}

export class AccountViewModel {
  async currentUser(): Promise<Result<UserProfile | undefined>> {
    const auth = appContainer.auth;
    if (!auth) { return accountUnavailable(); }
    return auth.getCurrentUser();
  }

  async orders(page: number): Promise<Result<PageResult<Order>>> {
    const session: SessionSnapshot = appContainer.session.current();
    if (session.userId === undefined) {
      return { ok: false, code: ErrorCode.UNAUTHENTICATED, message: '请先登录后查看历史订单。', retryable: false };
    }
    const orders = appContainer.orders;
    if (!orders) {
      return { ok: false, code: ErrorCode.STORAGE_ERROR, message: '历史订单服务暂不可用。', retryable: true };
    }
    try {
      const result = await orders.listOrders({ page: page, pageSize: 20 });
      if (!appContainer.session.isCurrent(session)) {
        return { ok: false, code: ErrorCode.SESSION_CHANGED, message: '登录状态已变化。', retryable: true };
      }
      return result;
    } catch (error) {
      return { ok: false, code: ErrorCode.STORAGE_ERROR, message: '无法读取历史订单，请重试。', retryable: true };
    }
  }
}

export function accountUnavailable<T>(): Result<T> {
  return { ok: false, code: ErrorCode.STORAGE_ERROR, message: '账户服务暂不可用，请重试。', retryable: true };
}

export function orderStatusText(status: string): string {
  switch (status) {
    case 'PENDING_PAYMENT': return '待支付';
    case 'PAID': return '已支付';
    case 'CANCELLED': return '已取消';
    default: return '状态未知';
  }
}

export function orderAmount(cents: number): string {
  const text = cents.toString().padStart(3, '0');
  return '¥' + text.slice(0, -2) + '.' + text.slice(-2);
}
