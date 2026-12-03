import { lineTotal } from '../../../common/utils/DomainRules';
import { appContainer } from '../../../infrastructure/AppContainer';
import { BudgetImpact, CartView, Product, ProductSort } from '../../../models/Models';
import { ErrorCode, Result } from '../../../models/contracts/Result';

const RELATED_PRODUCT_LIMIT: number = 4;

export function catalogQuantityLimit(unitPriceCents: number): number {
  return unitPriceCents === 0 ? 99 : Math.min(99, Math.floor(Number.MAX_SAFE_INTEGER / unitPriceCents));
}

export class CatalogDetailViewModel {
  async load(id: string): Promise<Result<Product>> {
    const service = appContainer.catalog;
    if (!service) {
      return { ok: false, code: ErrorCode.STORAGE_ERROR, retryable: true, message: '商品服务暂不可用。' };
    }
    try {
      return await service.getProduct(id);
    } catch (error) {
      return { ok: false, code: ErrorCode.STORAGE_ERROR, retryable: true, message: '商品信息读取失败，请重试。' };
    }
  }

  async relatedProducts(item: Product): Promise<Result<Product[]>> {
    const service = appContainer.catalog;
    if (!service) {
      return { ok: false, code: ErrorCode.STORAGE_ERROR, retryable: true, message: '商品服务暂不可用。' };
    }
    try {
      const result = await service.listProducts({
        categoryId: item.categoryId, sort: ProductSort.DEFAULT, page: 1, pageSize: RELATED_PRODUCT_LIMIT + 1
      });
      if (result.ok === false) {
        return result;
      }
      const items = result.value.items.filter((product: Product) => product.id !== item.id)
        .slice(0, RELATED_PRODUCT_LIMIT);
      return { ok: true, value: items };
    } catch (error) {
      return { ok: false, code: ErrorCode.STORAGE_ERROR, retryable: true, message: '同类商品加载失败。' };
    }
  }

  async budgetImpact(item: Product, quantity: number): Promise<Result<BudgetImpact> | undefined> {
    const budget = appContainer.budget;
    if (budget) {
      const shanghaiDate = new Date(Date.now() + 8 * 60 * 60 * 1000);
      const month = shanghaiDate.toISOString().slice(0, 7);
      return budget.getImpact(month, lineTotal(item.priceCents, quantity));
    }
    return undefined;
  }

  async add(item: Product, quantity: number): Promise<Result<CartView>> {
    const service = appContainer.cart;
    if (!service) {
      return { ok: false, code: ErrorCode.STORAGE_ERROR, retryable: false, message: '购物车服务暂不可用。' };
    }
    return service.add(item.id, quantity);
  }
}
