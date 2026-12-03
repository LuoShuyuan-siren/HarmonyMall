import { Theme } from '../../../common/theme/Theme';
import { Product } from '../../../models/Models';
import { getCatalogSpecifications } from '../services/CatalogSpecifications';
import { formatCatalogPrice } from './CatalogFormatting';

@Component
export struct CatalogComparisonSheet {
  @Prop products: Product[] = [];
  onRemove: (id: string) => void = () => {};

  @Builder
  productHeading(item: Product) {
    Column({ space: 8 }) {
      Text(item.name).fontSize(16).fontWeight(FontWeight.Medium).fontColor(Theme.PRIMARY)
      Button('移除').fontColor(Theme.PRIMARY).backgroundColor(Theme.CONTENT)
        .height(36).borderRadius(Theme.BUTTON_RADIUS)
        .accessibilityText('移除' + item.name)
        .onClick(() => { this.onRemove(item.id); })
    }
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  comparisonRow(label: string, left: string, right: string) {
    Column({ space: 6 }) {
      Divider().color(Theme.DIVIDER)
      Text(label).fontSize(13).fontColor(Theme.SECONDARY)
      Row({ space: 12 }) {
        Text(left).layoutWeight(1).fontSize(15).fontColor(Theme.PRIMARY)
        Text(right).layoutWeight(1).fontSize(15).fontColor(Theme.PRIMARY)
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  specifications(left: Product, right: Product) {
    this.comparisonRow('价格', formatCatalogPrice(left.priceCents), formatCatalogPrice(right.priceCents))
    this.comparisonRow('材质', getCatalogSpecifications(left.id)?.material ?? '未提供',
      getCatalogSpecifications(right.id)?.material ?? '未提供')
    this.comparisonRow('尺寸', getCatalogSpecifications(left.id)?.size ?? '未提供',
      getCatalogSpecifications(right.id)?.size ?? '未提供')
    this.comparisonRow('其他规格', getCatalogSpecifications(left.id)?.detail ?? '未提供',
      getCatalogSpecifications(right.id)?.detail ?? '未提供')
  }

  build() {
    Scroll() {
      Column({ space: 12 }) {
        if (this.products.length > 0) {
          Row({ space: 12 }) {
            this.productHeading(this.products[0])
            if (this.products.length === 2) {
              this.productHeading(this.products[1])
            } else {
              Text('再选一件同分类商品').layoutWeight(1).fontSize(15).fontColor(Theme.SECONDARY)
            }
          }
          .width('100%')
          .alignItems(VerticalAlign.Top)
        } else {
          Text('打开商品详情后，可加入对比。').fontSize(15).fontColor(Theme.SECONDARY)
        }
        if (this.products.length === 2) {
          this.specifications(this.products[0], this.products[1])
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding({ left: Theme.PAGE_MARGIN, right: Theme.PAGE_MARGIN, top: 12, bottom: 24 })
    }
    .width('100%')
    .scrollBar(BarState.Auto)
  }
}
