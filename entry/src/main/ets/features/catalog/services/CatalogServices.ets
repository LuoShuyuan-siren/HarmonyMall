import { common } from '@kit.AbilityKit';
import { util } from '@kit.ArkTS';
import { AppContainer } from '../../../infrastructure/AppContainer';
import { Category, PageResult, Product, ProductQuery, ProductSort } from '../../../models/Models';
import { ErrorCode, Failure, Result } from '../../../models/contracts/Result';
import { CatalogService } from '../../../models/contracts/Services';
import { CatalogRepository } from '../repositories/CatalogRepository';
import { catalogHistoryStore } from './CatalogHistoryStore';
import { CatalogSeedProduct, registerCatalogSpecifications } from './CatalogSpecifications';

interface CatalogSeed {
  categories: Category[];
  products: CatalogSeedProduct[];
}

export async function registerCatalogServices(container: AppContainer, context: common.Context): Promise<void> {
  const repository = new CatalogRepository(container.database);
  const bytes = await context.resourceManager.getRawFileContent('catalog/catalog.json');
  const seed = JSON.parse(util.TextDecoder.create('utf-8').decodeToString(bytes)) as CatalogSeed;
  validateSeed(seed);
  await repository.importSeed(seed.categories, seed.products);
  registerCatalogSpecifications(seed.products);
  await catalogHistoryStore.initialize(context);
  container.catalog = new LocalCatalogService(repository);
}

function validateSeed(seed: CatalogSeed): void {
  if (!seed || !Array.isArray(seed.categories) || !Array.isArray(seed.products)) {
    throw new Error('Invalid catalog data');
  }
  const categoryIds = new Set<string>();
  const productIds = new Set<string>();
  for (const category of seed.categories) {
    if (!category || typeof category.id !== 'string' || !category.id || categoryIds.has(category.id) ||
      typeof category.name !== 'string' || !category.name.trim() || category.name.length > 40 ||
      !Number.isSafeInteger(category.sortOrder)) {
      throw new Error('Invalid catalog category');
    }
    categoryIds.add(category.id);
  }
  for (const product of seed.products) {
    if (!product || typeof product.id !== 'string' || !product.id || productIds.has(product.id) ||
      !categoryIds.has(product.categoryId) || typeof product.name !== 'string' || !product.name.trim() ||
      typeof product.description !== 'string' || !product.description.trim() || !isMoney(product.priceCents) ||
      typeof product.imageKey !== 'string' || !/^[a-z0-9_]+$/.test(product.imageKey) ||
      typeof product.isActive !== 'boolean' || !Number.isSafeInteger(product.sortOrder) ||
      !Number.isSafeInteger(product.updatedAt) || product.updatedAt < 0) {
      throw new Error('Invalid catalog product');
    }
    productIds.add(product.id);
  }
}

function isMoney(cents: number): boolean {
  return Number.isSafeInteger(cents) && cents >= 0;
}

function storageError(): Failure {
  return { ok: false, code: ErrorCode.STORAGE_ERROR, retryable: true, message: '商品数据读取失败，请重试。' };
}

function invalid(message: string): Failure {
  return { ok: false, code: ErrorCode.VALIDATION_ERROR, retryable: false, message };
}

export class LocalCatalogService implements CatalogService {
  private readonly repository: CatalogRepository;

  constructor(repository: CatalogRepository) {
    this.repository = repository;
  }

  async listCategories(): Promise<Result<Category[]>> {
    try {
      return { ok: true, value: await this.repository.listCategories() };
    } catch (error) {
      return storageError();
    }
  }

  async listProducts(query: ProductQuery): Promise<Result<PageResult<Product>>> {
    const keyword = query.keyword?.trim();
    if (!Number.isSafeInteger(query.page) || query.page < 1 ||
      !Number.isSafeInteger(query.pageSize) || query.pageSize < 1 || query.pageSize > 50 ||
      !Number.isSafeInteger((query.page - 1) * query.pageSize + query.pageSize)) {
      return invalid('商品分页参数无效。');
    }
    if (keyword && keyword.length > 100) {
      return invalid('搜索关键词最多输入 100 字。');
    }
    if (query.sort !== ProductSort.DEFAULT && query.sort !== ProductSort.PRICE_ASC &&
      query.sort !== ProductSort.PRICE_DESC) {
      return invalid('商品排序方式无效。');
    }
    if ((query.minPriceCents !== undefined && !isMoney(query.minPriceCents)) ||
      (query.maxPriceCents !== undefined && !isMoney(query.maxPriceCents)) ||
      (query.minPriceCents !== undefined && query.maxPriceCents !== undefined &&
        query.minPriceCents > query.maxPriceCents)) {
      return invalid('请输入有效的价格区间。');
    }
    try {
      return {
        ok: true,
        value: await this.repository.listProducts({
          page: query.page, pageSize: query.pageSize, categoryId: query.categoryId, keyword,
          sort: query.sort, minPriceCents: query.minPriceCents, maxPriceCents: query.maxPriceCents
        })
      };
    } catch (error) {
      return storageError();
    }
  }

  async getProduct(id: string): Promise<Result<Product>> {
    if (!id.trim()) {
      return invalid('商品编号无效。');
    }
    try {
      const product = await this.repository.getProduct(id);
      if (!product) {
        return { ok: false, code: ErrorCode.NOT_FOUND, retryable: false, message: '没有找到这件商品。' };
      }
      return { ok: true, value: product };
    } catch (error) {
      return storageError();
    }
  }
}
