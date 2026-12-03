import { Theme } from '../../../common/theme/Theme';
import { Product } from '../../../models/Models';
import { openRoute, RouteName } from '../../../navigation/Routes';
import { formatCatalogPrice } from './CatalogFormatting';
import { CatalogImage } from './CatalogImage';

@Component
export struct CatalogProductCard {
  @Require @Prop product: Product;

  build() {
    Column({ space: 8 }) {
      CatalogImage({ imageKey: this.product.imageKey, label: this.product.name })
      Text(this.product.name)
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor(Theme.PRIMARY)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      Text(formatCatalogPrice(this.product.priceCents))
        .fontSize(14)
        .fontColor(Theme.SECONDARY)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .accessibilityGroup(true)
    .accessibilityText(this.product.name + ' ' + formatCatalogPrice(this.product.priceCents))
    .onClick(() => { openRoute(RouteName.PRODUCT_DETAIL, { id: this.product.id }); })
  }
}
