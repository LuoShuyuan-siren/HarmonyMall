import { Theme } from '../../../common/theme/Theme';
import { Product } from '../../../models/Models';
import { openRoute, RouteName } from '../../../navigation/Routes';
import { formatCatalogPrice } from './CatalogFormatting';
import { catalogDescriptionExcerpt, catalogHighlight, CatalogTextSpan } from './CatalogHighlight';
import { CatalogImage } from './CatalogImage';

@Component
export struct CatalogProductCard {
  @Require @Prop product: Product;
  @Prop keyword: string = '';

  @Builder
  highlighted(value: string, keyword: string, size: number, color: string, lines: number) {
    Text() {
      ForEach(catalogHighlight(value, keyword), (span: CatalogTextSpan) => {
        Span(span.value)
          .fontColor(span.matched ? Theme.PRIMARY : color)
          .fontWeight(span.matched ? FontWeight.Bold : FontWeight.Regular)
          .textBackgroundStyle({ color: span.matched ? Theme.DIVIDER : Color.Transparent })
      }, (span: CatalogTextSpan, index: number): string => index + ':' + span.value + ':' + span.matched)
    }
    .fontSize(size)
    .maxLines(lines)
    .textOverflow({ overflow: TextOverflow.Ellipsis })
  }

  build() {
    Column({ space: 8 }) {
      CatalogImage({ imageKey: this.product.imageKey, label: this.product.name })
      if (this.keyword) {
        this.highlighted(this.product.name, this.keyword, 15, Theme.PRIMARY, 2)
        if (catalogDescriptionExcerpt(this.product.name, this.product.description, this.keyword)) {
          this.highlighted(catalogDescriptionExcerpt(this.product.name, this.product.description, this.keyword),
            this.keyword, 13, Theme.SECONDARY, 2)
        }
      } else {
        Text(this.product.name)
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor(Theme.PRIMARY)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      Text(formatCatalogPrice(this.product.priceCents))
        .fontSize(14)
        .fontColor(Theme.SECONDARY)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .accessibilityGroup(true)
    .accessibilityText(this.product.name + ' ' + formatCatalogPrice(this.product.priceCents) + ' ' +
      catalogDescriptionExcerpt(this.product.name, this.product.description, this.keyword))
    .onClick(() => { openRoute(RouteName.PRODUCT_DETAIL, { id: this.product.id }); })
  }
}
