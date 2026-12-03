import { Product } from '../../../models/Models';

export interface CatalogRow {
  left: Product;
  right?: Product;
}

export class CatalogRowSource implements IDataSource {
  private rows: CatalogRow[] = [];
  private listeners: Set<DataChangeListener> = new Set();

  totalCount(): number {
    return this.rows.length;
  }

  getData(index: number): CatalogRow {
    return this.rows[index];
  }

  registerDataChangeListener(listener: DataChangeListener): void {
    this.listeners.add(listener);
  }

  unregisterDataChangeListener(listener: DataChangeListener): void {
    this.listeners.delete(listener);
  }

  replace(items: Product[]): void {
    const rows: CatalogRow[] = [];
    for (let index = 0; index < items.length; index += 2) {
      rows.push({ left: items[index], right: items[index + 1] });
    }
    this.rows = rows;
    this.listeners.forEach((listener: DataChangeListener) => listener.onDataReloaded());
  }
}
