import { FavoriteService } from '../../../models/contracts/Services';
import { ErrorCode, Result } from '../../../models/contracts/Result';
import { PageResult, Pagination, Product, SessionSnapshot } from '../../../models/Models';
import { SessionContext } from '../../../infrastructure/SessionContext';
import { FavoriteRepository } from '../repositories/FavoriteRepository';

export class FavoriteServiceImpl implements FavoriteService {
  private readonly repository: FavoriteRepository;
  private readonly session: SessionContext;

  constructor(repository: FavoriteRepository, session: SessionContext) {
    this.repository = repository;
    this.session = session;
  }

  private validProductId(productId: string): boolean {
    return productId.length > 0 && productId === productId.trim();
  }

  private failure<T>(code: ErrorCode, message: string, retryable: boolean = false): Result<T> {
    return { ok: false, code: code, message: message, retryable: retryable };
  }

  async list(query: Pagination): Promise<Result<PageResult<Product>>> {
    const snapshot: SessionSnapshot = this.session.current();
    if (!snapshot.userId) {
      return this.failure<PageResult<Product>>(ErrorCode.UNAUTHENTICATED, '请先登录');
    }
    if (!Number.isSafeInteger(query.page) || query.page < 1 ||
      !Number.isSafeInteger(query.pageSize) || query.pageSize < 1 || query.pageSize > 50 ||
      !Number.isSafeInteger((query.page - 1) * query.pageSize)) {
      return this.failure<PageResult<Product>>(ErrorCode.VALIDATION_ERROR, '分页参数无效');
    }
    try {
      const value: PageResult<Product> = await this.repository.list(snapshot, query);
      if (!this.session.isCurrent(snapshot)) {
        return this.failure<PageResult<Product>>(ErrorCode.SESSION_CHANGED, '登录状态已变化');
      }
      return { ok: true, value: value };
    } catch (error) {
      if (!this.session.isCurrent(snapshot)) {
        return this.failure<PageResult<Product>>(ErrorCode.SESSION_CHANGED, '登录状态已变化');
      }
      return this.failure<PageResult<Product>>(ErrorCode.STORAGE_ERROR, '读取收藏失败，请重试', true);
    }
  }

  async contains(productId: string): Promise<Result<boolean>> {
    const snapshot: SessionSnapshot = this.session.current();
    if (!snapshot.userId) {
      return this.failure<boolean>(ErrorCode.UNAUTHENTICATED, '请先登录');
    }
    if (!this.validProductId(productId)) {
      return this.failure<boolean>(ErrorCode.VALIDATION_ERROR, '商品标识无效');
    }
    try {
      const value: boolean = await this.repository.contains(snapshot, productId);
      if (!this.session.isCurrent(snapshot)) {
        return this.failure<boolean>(ErrorCode.SESSION_CHANGED, '登录状态已变化');
      }
      return { ok: true, value: value };
    } catch (error) {
      if (!this.session.isCurrent(snapshot)) {
        return this.failure<boolean>(ErrorCode.SESSION_CHANGED, '登录状态已变化');
      }
      return this.failure<boolean>(ErrorCode.STORAGE_ERROR, '读取收藏状态失败，请重试', true);
    }
  }

  async setFavorite(productId: string, desired: boolean): Promise<Result<boolean>> {
    const snapshot: SessionSnapshot = this.session.current();
    if (!snapshot.userId) {
      return this.failure<boolean>(ErrorCode.UNAUTHENTICATED, '请先登录');
    }
    if (!this.validProductId(productId) || typeof desired !== 'boolean') {
      return this.failure<boolean>(ErrorCode.VALIDATION_ERROR, '收藏参数无效');
    }
    try {
      const value: boolean | undefined = await this.repository.setDesired(snapshot, productId, desired, Date.now());
      if (!this.session.isCurrent(snapshot)) {
        return this.failure<boolean>(ErrorCode.SESSION_CHANGED, '登录状态已变化');
      }
      if (value === undefined) {
        return this.failure<boolean>(ErrorCode.NOT_FOUND, '商品不存在');
      }
      return { ok: true, value: value };
    } catch (error) {
      if (!this.session.isCurrent(snapshot)) {
        return this.failure<boolean>(ErrorCode.SESSION_CHANGED, '登录状态已变化');
      }
      return this.failure<boolean>(ErrorCode.STORAGE_ERROR, '修改收藏失败，请重试', true);
    }
  }
}
