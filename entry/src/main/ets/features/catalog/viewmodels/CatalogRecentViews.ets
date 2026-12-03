import { appContainer } from '../../../infrastructure/AppContainer';
import { Product, SessionSnapshot } from '../../../models/Models';
import { catalogHistoryStore } from '../services/CatalogHistoryStore';

const RECENT_LIMIT: number = 6;

class CatalogRecentViews {
  private session: SessionSnapshot = appContainer.session.current();
  private revision: number = 0;
  private listeners: Set<(items: Product[]) => void> = new Set();

  async refresh(): Promise<void> {
    if (!appContainer.session.isCurrent(this.session)) {
      this.session = appContainer.session.current();
      this.notify([]);
    }
    const session = this.session;
    const revision = ++this.revision;
    const ids = await catalogHistoryStore.read(catalogHistoryStore.key('recent', session.userId), RECENT_LIMIT);
    const service = appContainer.catalog;
    if (!service || revision !== this.revision || !appContainer.session.isCurrent(session)) {
      return;
    }
    const products = await Promise.all(ids.map(async (id: string): Promise<Product | undefined> => {
      try {
        const result = await service.getProduct(id);
        return result.ok === true && result.value.isActive ? result.value : undefined;
      } catch (error) {
        return undefined;
      }
    }));
    if (revision === this.revision && appContainer.session.isCurrent(session)) {
      const active: Product[] = [];
      for (const product of products) {
        if (product) {
          active.push(product);
        }
      }
      this.notify(active);
    }
  }

  async record(product: Product): Promise<void> {
    if (!product.isActive) {
      return;
    }
    const key = catalogHistoryStore.key('recent', appContainer.session.current().userId);
    const saved = catalogHistoryStore.update(key, RECENT_LIMIT, (ids: string[]): string[] =>
      [product.id].concat(ids.filter((id: string) => id !== product.id)));
    if (this.listeners.size > 0) {
      await this.refresh();
    }
    await saved;
  }

  async clear(): Promise<void> {
    const key = catalogHistoryStore.key('recent', appContainer.session.current().userId);
    this.revision++;
    const saved = catalogHistoryStore.update(key, RECENT_LIMIT, (): string[] => []);
    this.notify([]);
    await saved;
  }

  subscribe(listener: (items: Product[]) => void): void {
    this.listeners.add(listener);
    this.refresh();
  }

  unsubscribe(listener: (items: Product[]) => void): void {
    this.listeners.delete(listener);
  }

  private notify(items: Product[]): void {
    this.listeners.forEach((listener: (value: Product[]) => void) => listener(items));
  }
}

export const catalogRecentViews = new CatalogRecentViews();
