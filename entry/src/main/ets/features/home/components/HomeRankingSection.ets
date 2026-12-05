import { Theme } from '../../../common/theme/Theme';
import { Product } from '../../../models/Models';
import { CatalogProductCard } from '../../catalog/components/CatalogProductCard';

@Component
export struct HomeRankingSection {
  @Prop products: Product[] = [];
  onMore: () => void = () => {};
  build() {
    Column({ space: 16 }) {
      Row() {
        Text('简物精选').fontSize(24).fontWeight(FontWeight.Medium).fontColor(Theme.PRIMARY)
        Blank()
        Button('查看更多  ›').fontSize(13).fontColor(Theme.SECONDARY).backgroundColor(Theme.PAGE)
          .onClick(() => { this.onMore(); })
      }.width('100%').padding({ left: Theme.PAGE_MARGIN, right: Theme.PAGE_MARGIN })
      Text('推荐榜单 · 按商品默认顺序展示').fontSize(12).fontColor(Theme.SECONDARY).width('100%')
        .padding({ left: Theme.PAGE_MARGIN, right: Theme.PAGE_MARGIN })
      if (this.products.length > 0) {
        Scroll() {
          Row({ space: 16 }) {
            ForEach(this.products, (product: Product, index: number) => {
              Column({ space: 8 }) {
                Text('推荐 ' + (index + 1)).fontSize(12).fontColor(Theme.SECONDARY)
                CatalogProductCard({ product: product })
              }.width(150).alignItems(HorizontalAlign.Start)
            }, (product: Product): string => product.id)
          }.padding({ left: Theme.PAGE_MARGIN, right: Theme.PAGE_MARGIN })
        }.width('100%').scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off)
      } else { Text('暂无推荐商品').fontSize(14).fontColor(Theme.SECONDARY) }
    }.width('100%')
  }
}
