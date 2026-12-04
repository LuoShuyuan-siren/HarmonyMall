import { Product } from '../../../models/Models';

export interface CatalogSpecifications {
  material: string;
  size: string;
  detail: string;
}

export interface CatalogSeedProduct extends Product {
  specifications?: CatalogSpecifications;
  imageKeys?: string[];
}

const galleries = new Map<string, string[]>();

export function getCatalogImageKeys(product: Product): string[] {
  return (galleries.get(product.id) ?? [product.imageKey]).slice();
}

const specifications = new Map<string, CatalogSpecifications>();

export function registerCatalogSpecifications(products: CatalogSeedProduct[]): void {
  specifications.clear();
  galleries.clear();
  for (const product of products) {
    const keys: string[] = [product.imageKey];
    if (product.imageKeys) {
      for (const key of product.imageKeys) {
        if (/^[a-z0-9_]+$/.test(key) && keys.indexOf(key) < 0 && keys.length < 3) { keys.push(key); }
      }
    }
    galleries.set(product.id, keys);
    const spec = product.specifications;
    if (spec && typeof spec.material === 'string' && typeof spec.size === 'string' &&
      typeof spec.detail === 'string') {
      specifications.set(product.id, spec);
    }
  }
}

export function getCatalogSpecifications(id: string): CatalogSpecifications | undefined {
  return specifications.get(id);
}
