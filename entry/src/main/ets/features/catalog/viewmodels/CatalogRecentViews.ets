import { appContainer } from '../../../infrastructure/AppContainer';
import { Product, SessionSnapshot } from '../../../models/Models';

const RECENT_LIMIT: number = 6;

class CatalogRecentViews {
  private session: SessionSnapshot = appContainer.session.current();
  private items: Product[] = [];
  private listeners: Set<(items: Product[]) => void> = new Set();

  current(): Product[] {
    if (!appContainer.session.isCurrent(this.session)) {
      this.session = appContainer.session.current();
      this.items = [];
    }
    return this.items.slice();
  }

  record(product: Product): void {
    this.items = [product].concat(this.current().filter((item: Product) => item.id !== product.id))
      .slice(0, RECENT_LIMIT);
    this.notify();
  }

  clear(): void {
    this.items = [];
    this.notify();
  }

  subscribe(listener: (items: Product[]) => void): void {
    this.listeners.add(listener);
    listener(this.current());
  }

  unsubscribe(listener: (items: Product[]) => void): void {
    this.listeners.delete(listener);
  }

  private notify(): void {
    const items = this.current();
    this.listeners.forEach((listener: (value: Product[]) => void) => listener(items));
  }
}

export const catalogRecentViews = new CatalogRecentViews();
