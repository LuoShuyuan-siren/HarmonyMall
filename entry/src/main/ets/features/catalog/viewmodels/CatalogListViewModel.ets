import { appContainer } from '../../../infrastructure/AppContainer';
import { Product, ProductQuery, ProductSort } from '../../../models/Models';

const PAGE_SIZE: number = 8;

export enum CatalogLoad {
  IDLE,
  INITIAL,
  REFRESH,
  MORE
}

export interface CatalogListState {
  items: Product[];
  page: number;
  hasMore: boolean;
  loading: CatalogLoad;
  error: string;
}

export class CatalogListViewModel {
  private state: CatalogListState = { items: [], page: 0, hasMore: false, loading: CatalogLoad.IDLE, error: '' };
  private query: ProductQuery = { page: 1, pageSize: PAGE_SIZE, sort: ProductSort.DEFAULT };
  private failedLoad: CatalogLoad = CatalogLoad.INITIAL;
  private revision: number = 0;
  private readonly publish: (state: CatalogListState) => void;

  constructor(publish: (state: CatalogListState) => void) {
    this.publish = publish;
  }

  setQuery(categoryId: string, keyword: string, sort: ProductSort, minPriceCents?: number,
    maxPriceCents?: number): void {
    this.query = {
      categoryId: categoryId || undefined, keyword: keyword || undefined, sort, minPriceCents, maxPriceCents,
      page: 1, pageSize: PAGE_SIZE
    };
    this.fetch(CatalogLoad.INITIAL);
  }

  refresh(): void {
    if (this.state.loading !== CatalogLoad.INITIAL && this.state.loading !== CatalogLoad.REFRESH) {
      this.fetch(CatalogLoad.REFRESH);
    }
  }

  loadMore(): void {
    if (this.state.loading === CatalogLoad.IDLE && this.state.hasMore && !this.state.error) {
      this.fetch(CatalogLoad.MORE);
    }
  }

  retry(): void {
    if (this.state.error && this.state.loading === CatalogLoad.IDLE) {
      this.fetch(this.failedLoad);
    }
  }

  cancel(): void {
    this.revision++;
  }

  reset(): void {
    this.cancel();
    this.update({ items: [], page: 0, hasMore: false, loading: CatalogLoad.IDLE, error: '' });
  }

  private update(state: CatalogListState): void {
    this.state = state;
    this.publish(state);
  }

  private async fetch(kind: CatalogLoad): Promise<void> {
    const request = ++this.revision;
    const previous = this.state;
    const page = kind === CatalogLoad.MORE ? previous.page + 1 : 1;
    const items = kind === CatalogLoad.INITIAL ? [] : previous.items;
    const hasMore = kind === CatalogLoad.INITIAL ? false : previous.hasMore;
    this.update({ items, page: previous.page, hasMore, loading: kind, error: '' });
    try {
      const service = appContainer.catalog;
      if (!service) {
        this.fail(kind, items, previous.page, hasMore, '商品服务暂不可用。');
        return;
      }
      const result = await service.listProducts({
        categoryId: this.query.categoryId, keyword: this.query.keyword, sort: this.query.sort,
        minPriceCents: this.query.minPriceCents, maxPriceCents: this.query.maxPriceCents, page, pageSize: PAGE_SIZE
      });
      if (request !== this.revision) {
        return;
      }
      if (result.ok === false) {
        this.fail(kind, items, previous.page, hasMore, result.message);
        return;
      }
      this.update({
        items: kind === CatalogLoad.MORE ? items.concat(result.value.items) : result.value.items,
        page: result.value.page, hasMore: result.value.hasMore, loading: CatalogLoad.IDLE, error: ''
      });
    } catch (error) {
      if (request === this.revision) {
        this.fail(kind, items, previous.page, hasMore, '商品数据读取失败，请重试。');
      }
    }
  }

  private fail(kind: CatalogLoad, items: Product[], page: number, hasMore: boolean, error: string): void {
    this.failedLoad = kind;
    this.update({ items, page, hasMore, loading: CatalogLoad.IDLE, error });
  }
}
