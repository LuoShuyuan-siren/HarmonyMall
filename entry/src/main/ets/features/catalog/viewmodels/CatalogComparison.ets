import { appContainer } from '../../../infrastructure/AppContainer';
import { Product, SessionSnapshot } from '../../../models/Models';

class CatalogComparison {
  private session: SessionSnapshot = appContainer.session.current();
  private items: Product[] = [];

  current(): Product[] {
    if (!appContainer.session.isCurrent(this.session)) {
      this.session = appContainer.session.current();
      this.items = [];
    }
    return this.items.slice();
  }

  toggle(product: Product): string {
    const items = this.current();
    if (items.some((item: Product): boolean => item.id === product.id)) {
      this.remove(product.id);
      return '';
    }
    if (!product.isActive) {
      return '该商品已下架。';
    }
    if (items.length === 2) {
      return '已选两件商品。请打开对比，先移除一件。';
    }
    if (items.length && items[0].categoryId !== product.categoryId) {
      return '请选择同一分类的商品，或打开对比移除已选商品。';
    }
    this.items = items.concat(product);
    return '';
  }

  remove(id: string): void {
    this.items = this.current().filter((item: Product): boolean => item.id !== id);
  }
}

export const catalogComparison = new CatalogComparison();
