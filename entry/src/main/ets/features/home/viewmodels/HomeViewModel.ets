import { CatalogService } from '../../../models/contracts/Services';
import { Product, ProductSort } from '../../../models/Models';
import { HomeActivity, HomeCategory } from '../models/HomeActivity';
import { createHomeActivities } from '../services/HomeActivities';

@Observed
export class HomeViewModel {
  categories: HomeCategory[] = [];
  activities: HomeActivity[] = [];
  ranking: Product[] = [];
  recommendations: Product[] = [];
  selectedCategoryId: string = '';
  loading: boolean = false;
  recommendationLoading: boolean = false;
  error: string = '';
  recommendationError: string = '';
  hasMore: boolean = false;
  page: number = 0;
  private service?: CatalogService;
  private revision: number = 0;
  private recommendationRevision: number = 0;
  private active: boolean = false;
  private loaded: boolean = false;

  constructor(service?: CatalogService) { this.service = service; }

  async activate(): Promise<void> {
    this.active = true;
    if (!this.loaded) { await this.load(); }
    else if (this.page === 0 && !this.recommendationLoading) { await this.loadRecommendations(); }
  }

  suspend(): void {
    this.active = false;
    this.revision++;
    this.recommendationRevision++;
    this.loading = false;
    this.recommendationLoading = false;
  }

  async load(): Promise<void> {
    if (!this.active || this.loading) { return; }
    const service: CatalogService | undefined = this.service;
    if (service === undefined) { this.error = '商品服务暂不可用，请稍后重试。'; return; }
    const request: number = ++this.revision;
    this.loading = true;
    this.error = '';
    try {
      const categories = await service.listCategories();
      if (!this.current(request)) { return; }
      if (categories.ok === false) { this.error = categories.message; return; }
      const cards: HomeCategory[] = [];
      for (const category of categories.value) {
        let imageKey: string | undefined = undefined;
        try {
          const representative = await service.listProducts({ categoryId: category.id,
            sort: ProductSort.DEFAULT, page: 1, pageSize: 1 });
          if (!this.current(request)) { return; }
          if (representative.ok === true && representative.value.items.length > 0) {
            imageKey = representative.value.items[0].imageKey;
          }
        } catch (error) {
          if (!this.current(request)) { return; }
          // A missing representative image must not hide an otherwise valid category.
        }
        cards.push({ category: category, imageKey: imageKey });
      }
      this.categories = cards;
      this.activities = createHomeActivities(cards);
      const ranking = await service.listProducts({ sort: ProductSort.DEFAULT, page: 1, pageSize: 6 });
      if (!this.current(request)) { return; }
      if (ranking.ok === false) { this.error = ranking.message; return; }
      this.ranking = ranking.value.items;
      this.loaded = true;
      await this.loadRecommendations();
    } catch (error) {
      if (this.current(request)) { this.error = '首页商品加载失败，请重试。'; }
    } finally { if (this.current(request)) { this.loading = false; } }
  }

  async selectCategory(categoryId: string): Promise<void> {
    if (categoryId !== '' && !this.categories.some((item: HomeCategory): boolean => item.category.id === categoryId)) { return; }
    if (categoryId === this.selectedCategoryId && this.page > 0 && !this.recommendationError) { return; }
    this.selectedCategoryId = categoryId;
    await this.loadRecommendations();
  }

  async loadRecommendations(more: boolean = false): Promise<void> {
    if (!this.active || (more && (this.recommendationLoading || !this.hasMore || this.recommendationError.length > 0))) { return; }
    const service: CatalogService | undefined = this.service;
    if (service === undefined) { this.recommendationError = '商品服务暂不可用。'; return; }
    const request: number = ++this.recommendationRevision;
    const categoryId: string = this.selectedCategoryId;
    const page: number = more ? this.page + 1 : 1;
    this.recommendationLoading = true;
    this.recommendationError = '';
    if (!more) { this.recommendations = []; this.page = 0; this.hasMore = false; }
    try {
      const result = await service.listProducts({ categoryId: categoryId || undefined,
        sort: ProductSort.DEFAULT, page: page, pageSize: 8 });
      if (!this.active || request !== this.recommendationRevision) { return; }
      if (result.ok === false) { this.recommendationError = result.message; return; }
      const products: Product[] = more ? this.recommendations.slice() : [];
      for (const product of result.value.items) {
        if (!products.some((item: Product): boolean => item.id === product.id)) { products.push(product); }
      }
      this.recommendations = products;
      this.page = result.value.page;
      this.hasMore = result.value.hasMore;
    } catch (error) {
      if (this.active && request === this.recommendationRevision) { this.recommendationError = '精选好物加载失败，请重试。'; }
    } finally {
      if (this.active && request === this.recommendationRevision) { this.recommendationLoading = false; }
    }
  }

  selectedCategoryName(): string {
    const item: HomeCategory | undefined = this.categories.find((entry: HomeCategory): boolean => entry.category.id === this.selectedCategoryId);
    return item === undefined ? '全部分类' : item.category.name;
  }

  private current(request: number): boolean { return this.active && request === this.revision; }
}
