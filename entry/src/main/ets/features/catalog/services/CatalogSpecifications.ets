import { Product } from '../../../models/Models';

export interface CatalogSpecifications {
  material: string;
  size: string;
  detail: string;
}

export interface CatalogSeedProduct extends Product {
  specifications?: CatalogSpecifications;
}

const specifications = new Map<string, CatalogSpecifications>();

export function registerCatalogSpecifications(products: CatalogSeedProduct[]): void {
  specifications.clear();
  for (const product of products) {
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
