import { appContainer } from '../../../infrastructure/AppContainer';
import { catalogHistoryStore } from '../services/CatalogHistoryStore';

const SEARCH_HISTORY_LIMIT: number = 8;

class CatalogSearchHistory {
  current(): Promise<string[]> {
    return catalogHistoryStore.read(this.key(), SEARCH_HISTORY_LIMIT);
  }

  record(term: string): Promise<string[]> {
    const keyword = term.trim();
    if (!keyword || keyword.length > 100) {
      return this.current();
    }
    const folded = keyword.toLowerCase();
    return catalogHistoryStore.update(this.key(), SEARCH_HISTORY_LIMIT, (history: string[]): string[] =>
      [keyword].concat(history.filter((item: string) => item.toLowerCase() !== folded)));
  }

  clear(): Promise<string[]> {
    return catalogHistoryStore.update(this.key(), SEARCH_HISTORY_LIMIT, (): string[] => []);
  }

  private key(): string {
    return catalogHistoryStore.key('search', appContainer.session.current().userId);
  }
}

export const catalogSearchHistory = new CatalogSearchHistory();
