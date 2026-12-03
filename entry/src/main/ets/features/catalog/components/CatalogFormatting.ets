import { ProductSort } from '../../../models/Models';

export function formatCatalogPrice(cents: number): string {
  const digits = Math.abs(cents).toString().padStart(3, '0');
  const currency = '¥' + digits.slice(0, -2) + '.' + digits.slice(-2);
  return cents < 0 ? '-' + currency : currency;
}

// Empty input is optional; NaN indicates invalid input.
export function parseCatalogPrice(input: string): number | undefined {
  const text = input.trim();
  if (!text) {
    return undefined;
  }
  if (!/^\d+(\.\d{1,2})?$/.test(text)) {
    return NaN;
  }
  const parts = text.split('.');
  const digits = parts[0] + (parts[1] ?? '').padEnd(2, '0');
  const cents = Number(digits);
  return Number.isSafeInteger(cents) ? cents : NaN;
}

export function catalogSortLabel(sort: ProductSort): string {
  switch (sort) {
    case ProductSort.PRICE_ASC: return '价格从低到高';
    case ProductSort.PRICE_DESC: return '价格从高到低';
    default: return '默认排序';
  }
}
