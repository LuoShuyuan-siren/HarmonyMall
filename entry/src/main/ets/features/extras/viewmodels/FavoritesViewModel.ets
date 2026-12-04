import { Product, SessionSnapshot } from '../../../models/Models';
import { FavoriteService } from '../../../models/contracts/Services';
import { SessionContext } from '../../../infrastructure/SessionContext';

@Observed
export class FavoritesViewModel {
  items: Product[] = [];
  page: number = 0;
  readonly pageSize: number = 20;
  loading: boolean = false;
  refreshing: boolean = false;
  loadingMore: boolean = false;
  hasMore: boolean = false;
  error: string = '';
  removingIds: string[] = [];
  private service?: FavoriteService;
  private session: SessionContext;
  private requestId: number = 0;
  private snapshot: SessionSnapshot;
  private requiresReload: boolean = false;

  constructor(service: FavoriteService | undefined, session: SessionContext) {
    this.service = service;
    this.session = session;
    this.snapshot = session.current();
  }

  get empty(): boolean { return !this.loading && this.items.length === 0 && this.error.length === 0; }

  synchronizeSession(): void {
    if (!this.session.isCurrent(this.snapshot)) {
      this.requestId++;
      this.snapshot = this.session.current();
      this.items = [];
      this.page = 0;
      this.hasMore = false;
      this.removingIds = [];
      this.loading = false;
      this.refreshing = false;
      this.loadingMore = false;
      this.error = '';
      this.requiresReload = false;
    }
  }

  async load(refresh: boolean = false): Promise<void> {
    this.synchronizeSession();
    if (!refresh && (this.loading || this.refreshing || this.loadingMore)) { return; }
    const id: number = ++this.requestId;
    const snapshot: SessionSnapshot = this.session.current();
    this.loading = this.items.length === 0;
    this.refreshing = refresh;
    this.loadingMore = false;
    this.error = '';
    const service: FavoriteService | undefined = this.service;
    if (service === undefined) {
      this.error = '收藏服务尚未接入'; this.loading = false; this.refreshing = false; return;
    }
    try {
      const result = await service.list({ page: 1, pageSize: this.pageSize });
      if (!this.session.isCurrent(snapshot)) { this.synchronizeSession(); return; }
      if (id !== this.requestId) { return; }
      if (result.ok === false) { this.error = result.message; return; }
      this.items = result.value.items;
      this.page = 1;
      this.hasMore = result.value.hasMore;
      this.requiresReload = false;
    } catch (error) {
      if (id === this.requestId && this.session.isCurrent(snapshot)) { this.error = '读取收藏失败，请重试'; }
      this.synchronizeSession();
    } finally {
      if (id === this.requestId) { this.loading = false; this.refreshing = false; }
    }
  }

  async loadMore(): Promise<void> {
    this.synchronizeSession();
    if (this.requiresReload) { await this.load(true); return; }
    if (!this.hasMore || this.loading || this.refreshing || this.loadingMore || this.removingIds.length > 0) { return; }
    const id: number = this.requestId;
    const snapshot: SessionSnapshot = this.session.current();
    this.loadingMore = true;
    this.error = '';
    const service: FavoriteService | undefined = this.service;
    if (service === undefined) { this.error = '收藏服务尚未接入'; this.loadingMore = false; return; }
    try {
      const result = await service.list({ page: this.page + 1, pageSize: this.pageSize });
      if (!this.session.isCurrent(snapshot)) { this.synchronizeSession(); return; }
      if (id !== this.requestId) { return; }
      if (result.ok === false) { this.error = result.message; return; }
      const merged: Product[] = this.items.slice();
      for (const product of result.value.items) {
        if (!merged.some((item: Product): boolean => item.id === product.id)) { merged.push(product); }
      }
      this.items = merged;
      this.page = result.value.page;
      this.hasMore = result.value.hasMore;
    } catch (error) {
      if (id === this.requestId && this.session.isCurrent(snapshot)) { this.error = '加载更多失败，请重试'; }
      this.synchronizeSession();
    } finally { if (id === this.requestId) { this.loadingMore = false; } }
  }

  async remove(productId: string): Promise<void> {
    this.synchronizeSession();
    if (this.removingIds.length > 0 || this.loadingMore || this.refreshing || this.loading) { return; }
    const snapshot: SessionSnapshot = this.session.current();
    this.removingIds = this.removingIds.concat([productId]);
    const service: FavoriteService | undefined = this.service;
    if (service === undefined) { this.error = '收藏服务尚未接入'; this.removingIds = []; return; }
    try {
      const result = await service.setFavorite(productId, false);
      if (!this.session.isCurrent(snapshot)) { this.synchronizeSession(); return; }
      if (result.ok === false) { this.error = result.message; return; }
      if (result.value) { this.error = '收藏状态未更新，请重试'; return; }
      this.items = this.items.filter((item: Product): boolean => item.id !== productId);
      this.requiresReload = true;
      // Offset pages shift after deletion: reload from page one before paging again.
      await this.load(true);
    } catch (error) {
      if (this.session.isCurrent(snapshot)) { this.error = '取消收藏失败，请重试'; }
      this.synchronizeSession();
    } finally {
      if (this.session.isCurrent(snapshot)) { this.removingIds = this.removingIds.filter((id: string): boolean => id !== productId); }
    }
  }
}
